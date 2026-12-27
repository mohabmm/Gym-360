using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Nutrition.Application.Abstractions;
using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;
using GymApp.Modules.Nutrition.Application.Queries.GetMealPlanDetail;
using GymApp.Modules.Nutrition.Application.Queries.GetMealPlans;
using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.IntegrationEvents;
using static GymApp.Tests.Application.Nutrition.WrittenDiets;

namespace GymApp.Tests.Application.Nutrition;

/// <summary>
/// A coach's own diet templates: written once, kept private, and given to one client or several as
/// copies sized for each, which later changes to the template never touch.
/// </summary>
public sealed class DietTemplateTests
{
    private readonly IGymPlanService _features = Substitute.For<IGymPlanService>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly IMealPlanRepository _plans = Substitute.For<IMealPlanRepository>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly INutritionUnitOfWork _unitOfWork = Substitute.For<INutritionUnitOfWork>();

    private readonly DietCoach _coach = new(Guid.NewGuid(), Guid.NewGuid());
    private readonly Guid _mona = Guid.NewGuid();
    private readonly Guid _omar = Guid.NewGuid();
    private readonly List<MealPlan> _saved = new();
    private readonly DietTemplateHandler _templates;
    private readonly ShareDietHandler _share;

    public DietTemplateTests()
    {
        MealPlansAreOn(true);
        _assignments.GetClientsForTrainerAsync(_coach.TrainerId, _coach.GymId, Arg.Any<CancellationToken>()).Returns(new[] { _mona, _omar });
        _plans.AddAsync(Arg.Do<MealPlan>(_saved.Add), Arg.Any<CancellationToken>());
        var access = new DietAccess(_features, _assignments);
        _templates = new DietTemplateHandler(access, _plans, _unitOfWork);
        _share = new ShareDietHandler(access, _plans, new DietGiver(_plans, _events, _unitOfWork));
    }

    // ------------------------------------------------------------------ writing one

    [Fact]
    public async Task A_new_template_is_the_coachs_own_and_no_client_hears_of_it()
    {
        var saved = (await _templates.Handle(new CreateDietTemplateCommand(_coach, Of()), default)).Value;

        (saved.IsTemplate, saved.ClientId, saved.TrainerId, saved.Name).Should().Be((true, null, _coach.TrainerId, "تنشيف"));
        saved.Days.Should().HaveCount(7);
        _saved.Should().ContainSingle();
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
        _events.DidNotReceiveWithAnyArgs().Enqueue(default!);
    }

    [Fact]
    public async Task Changing_a_template_changes_its_name_and_meals_and_tells_no_client()
    {
        var template = Kept(Of());

        var changed = (await _templates.Handle(new ChangeDietTemplateCommand(Ref(template), Of(Rice with { Quantity = 100 }) with { Name = "تنشيف ٢" }), default)).Value;

        (changed.Id, changed.Name, changed.IsTemplate).Should().Be((template.Id, "تنشيف ٢", true));
        changed.Days.Should().OnlyContain(d => d.PlannedMeals.Single().FoodItems.Single().Quantity == 100);
        _events.DidNotReceiveWithAnyArgs().Enqueue(default!);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_plan_given_before_stays_as_it_was_when_the_template_changes_or_goes()
    {
        var template = Kept(Of());
        await ShareAsync(template, new SharedClientInput(_mona));
        var given = _saved.Single();

        await _templates.Handle(new ChangeDietTemplateCommand(Ref(template), Of(Rice with { Quantity = 50 }) with { Name = "غيره" }), default);
        await _templates.Handle(new DeleteDietTemplateCommand(Ref(template)), default);

        given.Name.Should().Be("تنشيف");
        given.Days.Should().OnlyContain(d => d.PlannedMeals.Single().FoodItems.Single().Quantity == 300);
        _plans.Received(1).Remove(template);
        _plans.DidNotReceive().Remove(given);
    }

    [Fact]
    public async Task A_template_that_is_not_the_coachs_is_not_found()
    {
        var stranger = new DietTemplateRef(_coach, Guid.NewGuid());

        Error[] errors =
        {
            (await _templates.Handle(new GetDietTemplateQuery(stranger), default)).Error,
            (await _templates.Handle(new PreviewDietTemplateQuery(stranger, 1800), default)).Error,
            (await _templates.Handle(new ChangeDietTemplateCommand(stranger, Of()), default)).Error,
            (await _templates.Handle(new DeleteDietTemplateCommand(stranger), default)).Error,
            (await _share.Handle(new ShareDietTemplateCommand(stranger, new() { new(_mona) }), default)).Error,
        };

        errors.Should().OnlyContain(e => e.Code == "Nutrition.Diet.TemplateNotFound");
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task A_gym_without_meal_plans_gets_none_of_it()
    {
        MealPlansAreOn(false);
        var template = Ref(Kept(Of()));

        (await _templates.Handle(new ListDietTemplatesQuery(_coach), default)).IsFailure.Should().BeTrue();
        (await _templates.Handle(new GetDietTemplateQuery(template), default)).IsFailure.Should().BeTrue();
        (await _templates.Handle(new PreviewDietTemplateQuery(template, 1800), default)).IsFailure.Should().BeTrue();
        (await _templates.Handle(new CreateDietTemplateCommand(_coach, Of()), default)).IsFailure.Should().BeTrue();
        (await _templates.Handle(new ChangeDietTemplateCommand(template, Of()), default)).IsFailure.Should().BeTrue();
        (await _templates.Handle(new DeleteDietTemplateCommand(template), default)).IsFailure.Should().BeTrue();
        (await _share.Handle(new ListDietClientsQuery(_coach), default)).IsFailure.Should().BeTrue();
        (await _share.Handle(new ShareDietTemplateCommand(template, new() { new(_mona) }), default)).IsFailure.Should().BeTrue();
    }

    [Fact]
    public async Task The_list_says_what_the_coach_needs_to_pick_one()
    {
        var counted = Kept(Of() with { NameEn = "Cut" });
        var typed = Kept(Of(Typed) with { Name = "بكلامي" });
        _plans.GetTemplatesAsync(new GymCoach(_coach.TrainerId, _coach.GymId), Arg.Any<CancellationToken>()).Returns(new List<MealPlan> { counted, typed });

        var list = (await _templates.Handle(new ListDietTemplatesQuery(_coach), default)).Value;

        list.Should().Equal(
            new DietTemplateDto(counted.Id, "تنشيف", "Cut", 2000, 1, new DietSizeRangeDto(1200, 3200), HasTypedFoods: false),
            new DietTemplateDto(typed.Id, "بكلامي", null, 0, 1, null, HasTypedFoods: true));
    }

    // ------------------------------------------------------------------ sizing

    [Fact]
    public async Task Extreme_sizes_are_refused_and_nobody_gets_anything()
    {
        var template = Kept(Of());

        foreach (var calories in new[] { 1199, 3201, 0 })
        {
            (await ShareAsync(template, new(_omar), new(_mona, calories))).Error.Code.Should().Be("Nutrition.Diet.InvalidSize");
            (await _templates.Handle(new PreviewDietTemplateQuery(Ref(template), calories), default)).Error.Code.Should().Be("Nutrition.Diet.InvalidSize");
        }
        _saved.Should().BeEmpty();
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task The_coach_sees_the_very_amounts_the_client_will_get()
    {
        var template = Kept(Of());

        var seen = (await _templates.Handle(new PreviewDietTemplateQuery(Ref(template), 1600), default)).Value;
        await ShareAsync(template, new SharedClientInput(_mona, 1600));

        seen.Select(d => d.PlannedMeals.Single().FoodItems.Single().Quantity)
            .Should().Equal(_saved.Single().Days.Select(d => d.PlannedMeals.Single().FoodItems.Single().Quantity));
    }

    // Seen on the live app: the database keeps the days in no order, so the size sheet showed Friday first.
    [Fact]
    public async Task The_week_is_shown_from_Saturday_however_it_was_stored()
    {
        var written = Of();
        var template = Ref(Kept(written with { Days = written.Days.OrderBy(d => d.DayOfWeek.ToString()).ToList() }));

        var opened = (await _templates.Handle(new GetDietTemplateQuery(template), default)).Value.Days;
        var sized = (await _templates.Handle(new PreviewDietTemplateQuery(template, 1600), default)).Value;

        foreach (var days in new[] { opened, sized })
            days.Select(d => d.DayOfWeek).Should().Equal(
                DayOfWeek.Saturday, DayOfWeek.Sunday, DayOfWeek.Monday, DayOfWeek.Tuesday,
                DayOfWeek.Wednesday, DayOfWeek.Thursday, DayOfWeek.Friday);
    }

    // ------------------------------------------------------------------ sharing

    [Fact]
    public async Task Several_clients_get_a_copy_each_and_each_is_told()
    {
        var template = Kept(Of());

        var shared = (await ShareAsync(template, new SharedClientInput(_mona), new SharedClientInput(_omar, 1500))).Value;

        shared.Clients.Should().Be(2);
        _saved.Select(p => (p.ClientId, p.IsTemplate, (int)p.DailyCalorieTarget)).Should().Equal((_mona, false, 0), (_omar, false, 1500));
        _saved.Select(p => p.Id).Should().OnlyHaveUniqueItems().And.NotContain(template.Id);
        foreach (var client in new[] { _mona, _omar })
            _events.Received(1).Enqueue(Arg.Is<MealPlanAssignedIntegrationEvent>(e => e.MemberId == client && !e.IsEdit && e.PlanName == "تنشيف"));
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
        template.IsTemplate.Should().BeTrue("it is still there for the next client");
        template.ClientId.Should().BeNull();
    }

    // The database keeps a meal that two days or two plans share on one of them only.
    [Fact]
    public async Task No_two_plans_or_days_share_a_meal()
    {
        var template = Kept(Of());

        await ShareAsync(template, new SharedClientInput(_mona, 1500), new SharedClientInput(_omar, 1500));

        var meals = _saved.Append(template).SelectMany(p => p.Days).SelectMany(d => d.PlannedMeals).ToList();
        meals.Distinct(ReferenceEqualityComparer.Instance).Should().HaveCount(meals.Count).And.HaveCount(21);
    }

    [Fact]
    public async Task One_person_who_is_not_the_coachs_client_stops_it_for_everyone()
    {
        var result = await ShareAsync(Kept(Of()), new SharedClientInput(_mona), new SharedClientInput(Guid.NewGuid()));

        result.Error.Code.Should().Be("Nutrition.Diet.Forbidden");
        _saved.Should().BeEmpty();
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task Someone_who_already_follows_a_plan_gets_the_new_one_beside_it_not_an_edit_of_it()
    {
        _plans.GetCurrentForClientsAsync(default, default!).ReturnsForAnyArgs(new List<CurrentPlan> { new(_omar, "رمضان", "Ramadan", 1900) });

        (await ShareAsync(Kept(Of()), new SharedClientInput(_omar))).IsSuccess.Should().BeTrue();

        _saved.Should().ContainSingle(p => p.ClientId == _omar && p.Name == "تنشيف");
        _plans.DidNotReceiveWithAnyArgs().Remove(default!);
        _events.Received(1).Enqueue(Arg.Is<MealPlanAssignedIntegrationEvent>(e => e.MemberId == _omar && !e.IsEdit));
    }

    [Fact]
    public async Task The_coach_sees_who_already_follows_a_plan()
    {
        _plans.GetCurrentForClientsAsync(_coach.GymId, Arg.Is<IReadOnlyCollection<Guid>>(ids => ids.Count == 2), Arg.Any<CancellationToken>())
            .Returns(new List<CurrentPlan> { new(_omar, "رمضان", "Ramadan", 1900) });

        var clients = (await _share.Handle(new ListDietClientsQuery(_coach), default)).Value;

        clients.Should().Equal(new DietClientDto(_mona, null, null, 0), new DietClientDto(_omar, "رمضان", "Ramadan", 1900));
    }

    // ------------------------------------------------------------------ private to the coach

    [Fact]
    public async Task The_older_lists_show_a_template_to_its_coach_only()
    {
        var template = Kept(Of());
        var given = _coach.TemplateOf(Of() with { Name = "خطة منى" });
        given.AssignToClient(_mona);
        typeof(MealPlan).GetProperty(nameof(MealPlan.IsTemplate))!.SetValue(given, false);
        _plans.GetByTrainerAsync(_coach.TrainerId, _coach.GymId, Arg.Any<CancellationToken>()).Returns(new List<MealPlan> { template, given });
        _plans.GetByIdAsync(template.Id, Arg.Any<CancellationToken>()).Returns(template);
        var list = new GetMealPlansQueryHandler(_plans);
        var detail = new GetMealPlanDetailQueryHandler(_plans);

        (await list.Handle(new GetMealPlansQuery(_coach.TrainerId, _coach.GymId, _coach.TrainerId), default)).Value.Should().HaveCount(2);
        (await list.Handle(new GetMealPlansQuery(_coach.TrainerId, _coach.GymId, _mona), default)).Value.Should().ContainSingle(p => p.Id == given.Id);
        (await detail.Handle(new GetMealPlanDetailQuery(template.Id, _coach.TrainerId), default)).IsSuccess.Should().BeTrue();
        (await detail.Handle(new GetMealPlanDetailQuery(template.Id, _mona), default)).Error.Code.Should().Be("Nutrition.MealPlanNotFound");
    }

    // ------------------------------------------------------------------ what is refused

    [Fact]
    public void A_template_needs_a_name_and_a_meal_like_any_plan()
    {
        bool Creates(WrittenDietInput diet) => new CreateDietTemplateCommandValidator().Validate(new CreateDietTemplateCommand(_coach, diet)).IsValid;
        bool Changes(WrittenDietInput diet) =>
            new ChangeDietTemplateCommandValidator().Validate(new ChangeDietTemplateCommand(new DietTemplateRef(_coach, Guid.NewGuid()), diet)).IsValid;

        foreach (var takes in new Func<WrittenDietInput, bool>[] { Creates, Changes })
        {
            takes(Of()).Should().BeTrue();
            takes(Of() with { Name = " " }).Should().BeFalse();
            takes(Of() with { Days = new() }).Should().BeFalse();
        }
    }

    [Fact]
    public void Sharing_needs_clients_each_once()
    {
        bool Shares(params SharedClientInput[] clients) => new ShareDietTemplateCommandValidator()
            .Validate(new ShareDietTemplateCommand(new DietTemplateRef(_coach, Guid.NewGuid()), clients.ToList())).IsValid;

        Shares(new(_mona), new(_omar, 1500)).Should().BeTrue();
        Shares().Should().BeFalse();
        Shares(new(_mona), new(_mona, 1500)).Should().BeFalse("two plans for one client at once");
        Shares(new SharedClientInput(Guid.Empty)).Should().BeFalse();
    }

    // ------------------------------------------------------------------ helpers

    private void MealPlansAreOn(bool on) =>
        _features.IsFeatureEnabledAsync(_coach.GymId, "meal_plans", Arg.Any<CancellationToken>()).Returns(on);

    private DietTemplateRef Ref(MealPlan template) => new(_coach, template.Id);

    private Task<Result<SharedDietDto>> ShareAsync(MealPlan template, params SharedClientInput[] clients) =>
        _share.Handle(new ShareDietTemplateCommand(Ref(template), clients.ToList()), default);

    /// <summary>A template the coach already has.</summary>
    private MealPlan Kept(WrittenDietInput diet)
    {
        var template = _coach.TemplateOf(diet);
        _plans.GetTemplateAsync(new GymCoach(_coach.TrainerId, _coach.GymId), template.Id, Arg.Any<CancellationToken>()).Returns(template);
        return template;
    }
}
