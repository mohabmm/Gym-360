using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Domain.Diet;
using GymApp.Modules.Nutrition.Domain.Repositories;

namespace GymApp.Modules.Nutrition.Application.Diets;

/// <summary>
/// The coach gives a template to one client or several at once: each gets a plan of their own that
/// takes the place of the one they follow, and is notified.
/// </summary>
internal sealed class ShareDietHandler
    : IQueryHandler<ListDietClientsQuery, IReadOnlyList<DietClientDto>>,
      ICommandHandler<ShareDietTemplateCommand, SharedDietDto>
{
    private readonly DietAccess _access;
    private readonly IMealPlanRepository _plans;
    private readonly DietGiver _giver;

    public ShareDietHandler(DietAccess access, IMealPlanRepository plans, DietGiver giver)
    {
        _access = access;
        _plans = plans;
        _giver = giver;
    }

    public async Task<Result<IReadOnlyList<DietClientDto>>> Handle(ListDietClientsQuery request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureMealPlansAsync(request.Coach.GymId, cancellationToken);
        if (enabled.IsFailure)
            return Result.Failure<IReadOnlyList<DietClientDto>>(enabled.Error);
        var clients = await _access.ClientsOfAsync(request.Coach, cancellationToken);
        var following = (await _plans.GetCurrentForClientsAsync(request.Coach.GymId, clients, cancellationToken)).ToDictionary(p => p.ClientId);
        return Result.Success<IReadOnlyList<DietClientDto>>(clients.Select(id => ToDto(id, following.GetValueOrDefault(id))).ToList());
    }

    public async Task<Result<SharedDietDto>> Handle(ShareDietTemplateCommand request, CancellationToken cancellationToken)
    {
        var found = await _access.FindTemplateAsync(request.Template, _plans, cancellationToken);
        if (found.IsFailure)
            return Result.Failure<SharedDietDto>(found.Error);
        var template = found.Value;
        var clients = await _access.ClientsOfAsync(request.Template.Coach, cancellationToken);
        if (request.Clients.Any(c => !clients.Contains(c.ClientId)))
            return Result.Failure<SharedDietDto>(DietErrors.NotYourClient);
        if (request.Clients.Any(c => !DietSizer.CanBe(template, c.Calories)))
            return Result.Failure<SharedDietDto>(DietErrors.InvalidSize);

        var given = await _giver.GiveAllAsync(
            request.Clients.ToDictionary(c => c.ClientId, c => DietSizer.CopyOf(template, c.Calories)), cancellationToken);
        return given.IsFailure
            ? Result.Failure<SharedDietDto>(given.Error)
            : Result.Success(new SharedDietDto(request.Clients.Count));
    }

    private static DietClientDto ToDto(Guid clientId, CurrentPlan? plan) =>
        new(clientId, plan?.Name, plan?.NameEn, (int)(plan?.DailyCalories ?? 0));
}
