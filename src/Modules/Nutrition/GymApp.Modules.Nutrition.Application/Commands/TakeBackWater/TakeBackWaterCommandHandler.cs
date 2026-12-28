using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Nutrition.Domain.Errors;
using GymApp.Modules.Nutrition.Domain.Repositories;

namespace GymApp.Modules.Nutrition.Application.Commands.TakeBackWater;

internal sealed class TakeBackWaterCommandHandler : ICommandHandler<TakeBackWaterCommand>
{
    private readonly IWaterLogRepository _waterLogRepository;

    public TakeBackWaterCommandHandler(IWaterLogRepository waterLogRepository)
    {
        _waterLogRepository = waterLogRepository;
    }

    // Someone else's glass reads the same as one that is not there, so nobody learns whose it is.
    public async Task<Result> Handle(TakeBackWaterCommand request, CancellationToken cancellationToken) =>
        await _waterLogRepository.TakeBackEntryAsync(request.UserId, request.EntryId, cancellationToken)
            ? Result.Success()
            : Result.Failure(NutritionErrors.WaterEntryNotFound(request.EntryId));
}
