using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Mappers;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// The member's "أكل النهارده" card: today's meals from their current plan and a one-tap tick
/// that logs the meal into today's food log (once — a second tap changes nothing), and taking a
/// tick back. The coach sees the week in <see cref="GetClientDietQuery"/>.
/// </summary>
internal sealed class MemberDietHandler
    : IQueryHandler<GetTodayMealsQuery, TodayMealsDto?>,
      ICommandHandler<CompleteTodayMealCommand, TodayMealsDto>,
      ICommandHandler<UndoTodayMealCommand, TodayMealsDto>,
      IQueryHandler<GetClientDietQuery, ClientDietDto>
{
    private const int WeekDays = 7;

    private readonly DietAccess _access;
    private readonly IMealPlanRepository _plans;
    private readonly IFoodLogRepository _logs;
    private readonly INutritionUnitOfWork _unitOfWork;

    public MemberDietHandler(DietAccess access, IMealPlanRepository plans, IFoodLogRepository logs, INutritionUnitOfWork unitOfWork)
    {
        _access = access;
        _plans = plans;
        _logs = logs;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<TodayMealsDto?>> Handle(GetTodayMealsQuery request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureTrackingAsync(request.GymId, cancellationToken);
        if (enabled.IsFailure)
            return Result.Failure<TodayMealsDto?>(enabled.Error);
        var plan = await _plans.GetCurrentForClientAsync(new GymClient(request.MemberId, request.GymId), cancellationToken);
        if (plan is null)
            return Result.Success<TodayMealsDto?>(null);
        var today = DietCalendar.Today();
        var log = await _logs.GetByUserAndDateAsync(request.MemberId, request.GymId, today, cancellationToken);
        return Result.Success<TodayMealsDto?>(ToToday(plan, today, log));
    }

    public Task<Result<TodayMealsDto>> Handle(CompleteTodayMealCommand request, CancellationToken cancellationToken) =>
        ChangeTickAsync(new GymClient(request.MemberId, request.GymId), request.Meal, (log, day) =>
        {
            if (MealsDone.Match(log, day)[request.Meal.Index] is not null)
                return false;
            var eaten = Eaten(day, request);
            log.AddMeal(eaten.MealType, eaten.FoodItems);
            return true;
        }, cancellationToken);

    public Task<Result<TodayMealsDto>> Handle(UndoTodayMealCommand request, CancellationToken cancellationToken) =>
        ChangeTickAsync(new GymClient(request.MemberId, request.GymId), request.Meal, (log, day) =>
            MealsDone.Match(log, day)[request.Meal.Index] is { } entry && log.RemoveMeal(entry.Id).IsSuccess, cancellationToken);

    /// <summary>Lets <paramref name="change"/> edit today's log for the meal; saved only when it says it did.</summary>
    private async Task<Result<TodayMealsDto>> ChangeTickAsync(
        GymClient member, TodayMealRef meal, Func<FoodLog, MealPlanDay, bool> change, CancellationToken cancellationToken)
    {
        var today = DietCalendar.Today();
        var found = await DayWithMealAsync(member, today, meal, cancellationToken);
        if (found.IsFailure)
            return Result.Failure<TodayMealsDto>(found.Error);
        var (plan, day) = found.Value;
        var log = await LogFor(member, today, cancellationToken);
        if (change(log, day))
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(ToToday(plan, today, log));
    }

    /// <summary>The member's plan and its day on <paramref name="date"/>, when that day has <paramref name="meal"/>.</summary>
    private async Task<Result<(MealPlan Plan, MealPlanDay Day)>> DayWithMealAsync(
        GymClient member, DateOnly date, TodayMealRef meal, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureTrackingAsync(member.GymId, cancellationToken);
        if (enabled.IsFailure)
            return Result.Failure<(MealPlan, MealPlanDay)>(enabled.Error);
        var plan = await _plans.GetCurrentForClientAsync(member, cancellationToken);
        if (plan is null)
            return Result.Failure<(MealPlan, MealPlanDay)>(DietErrors.NoPlan);
        if (meal.PlanId is { } seen && seen != plan.Id)
            return Result.Failure<(MealPlan, MealPlanDay)>(DietErrors.PlanChanged);
        var day = DayOf(plan, date);
        return day is not null && meal.Index >= 0 && meal.Index < day.PlannedMeals.Count
            ? Result.Success((plan, day))
            : Result.Failure<(MealPlan, MealPlanDay)>(DietErrors.MealNotFound);
    }

    /// <summary>What the member ate: the alternative when they said so and there is one.</summary>
    private static PlannedMeal Eaten(MealPlanDay day, CompleteTodayMealCommand request)
    {
        var meal = day.PlannedMeals[request.Meal.Index];
        return request.Alternative ? MealsDone.AlternativeAt(day, request.Meal.Index) ?? meal : meal;
    }

    public async Task<Result<ClientDietDto>> Handle(GetClientDietQuery request, CancellationToken cancellationToken)
    {
        var allowed = await _access.EnsureCoachReadsAsync(request.Coach, request.ClientId, cancellationToken);
        if (allowed.IsFailure)
            return Result.Failure<ClientDietDto>(allowed.Error);
        var client = new GymClient(request.ClientId, request.Coach.GymId);
        var plan = await _plans.GetCurrentForClientAsync(client, cancellationToken);
        if (plan is null)
            return Result.Success(new ClientDietDto(null, new List<DietDayAdherenceDto>()));

        var today = DietCalendar.Today();
        var from = today.AddDays(1 - WeekDays);
        var logs = await _logs.GetByUserAsync(request.ClientId, request.Coach.GymId, new DateRange(from, today), cancellationToken);
        var versions = await _plans.GetForClientSinceAsync(client, DietCalendar.StartOf(from), cancellationToken);
        var week = Enumerable.Range(0, WeekDays).Select(i => from.AddDays(i)).Select(date =>
            Adherence(date, date == today ? new[] { plan } : PlansOn(versions, date), logs.FirstOrDefault(l => l.Date == date))).ToList();
        return Result.Success(new ClientDietDto(NutritionMapper.ToMealPlanDetailDto(plan), week));
    }

    /// <summary>
    /// The plans the client had during <paramref name="date"/>: the one the day started with and the
    /// ones given that day. A changed plan must not rewrite the days before it, and days before the
    /// first plan, or after a stopped one, had no meals to tick.
    /// </summary>
    private static IEnumerable<MealPlan> PlansOn(IReadOnlyList<MealPlan> versions, DateOnly date)
    {
        var before = versions.LastOrDefault(p => DietCalendar.DateOf(p.CreatedAt) < date);
        if (before?.StoppedAt is { } stopped && DietCalendar.DateOf(stopped) < date)
            before = null;
        var given = versions.Where(p => DietCalendar.DateOf(p.CreatedAt) == date);
        return before is null ? given : given.Prepend(before);
    }

    /// <summary>
    /// The day against the plan it was followed by: of several in one day, the one with the most
    /// meals ticked, so a plan changed in the evening does not wipe what was eaten before it.
    /// </summary>
    private static DietDayAdherenceDto Adherence(DateOnly date, IEnumerable<MealPlan> plans, FoodLog? log) =>
        plans.Select(plan => DayOf(plan, date)).OfType<MealPlanDay>().Reverse()
            .Select(day => new DietDayAdherenceDto(date, MealsDone.CountDone(log, day), day.PlannedMeals.Count))
            .MaxBy(day => day.MealsDone) ?? new DietDayAdherenceDto(date, 0, 0);

    private async Task<FoodLog> LogFor(GymClient member, DateOnly today, CancellationToken cancellationToken)
    {
        var log = await _logs.GetByUserAndDateAsync(member.ClientId, member.GymId, today, cancellationToken);
        if (log is not null)
            return log;
        log = FoodLog.Create(member.ClientId, member.GymId, today);
        await _logs.AddAsync(log, cancellationToken);
        return log;
    }

    private static MealPlanDay? DayOf(MealPlan plan, DateOnly date) => plan.Days.FirstOrDefault(d => d.DayOfWeek == date.DayOfWeek);

    private static TodayMealsDto ToToday(MealPlan plan, DateOnly today, FoodLog? log)
    {
        var day = DayOf(plan, today);
        return new TodayMealsDto(plan.Id, plan.Name, today, plan.DailyCalorieTarget,
            NutritionMapper.ToMacroTargetsDto(plan.MacroTargets), day is null ? new List<TodayMealDto>() : MealsOf(day, log),
            log?.Meals.Sum(m => m.TotalCalories) ?? 0);
    }

    private static List<TodayMealDto> MealsOf(MealPlanDay day, FoodLog? log)
    {
        var done = MealsDone.Match(log, day);
        return day.PlannedMeals.Select((meal, i) =>
        {
            var alternative = MealsDone.AlternativeAt(day, i);
            return new TodayMealDto(i, NutritionMapper.ToPlannedMealDto(meal),
                alternative is null ? null : NutritionMapper.ToPlannedMealDto(alternative),
                done[i] is not null, MealsDone.IsAlternative(done[i], day, i));
        }).ToList();
    }
}
