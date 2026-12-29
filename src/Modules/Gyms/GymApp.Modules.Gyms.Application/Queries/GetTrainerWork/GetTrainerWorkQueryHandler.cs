using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Gyms.Application.DTOs;
using GymApp.Modules.Gyms.Application.Services;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Application.Queries.GetTrainerWork;

internal sealed class GetTrainerWorkQueryHandler : IQueryHandler<GetTrainerWorkQuery, TrainerWorkDto>
{
    private readonly IGymRepository _gyms;
    private readonly TrainerExit _coaches;
    private readonly ICoachClients _clients;
    private readonly IUserProfileLookup _people;

    public GetTrainerWorkQueryHandler(
        IGymRepository gyms, TrainerExit coaches, ICoachClients clients, IUserProfileLookup people)
    {
        _gyms = gyms;
        _coaches = coaches;
        _clients = clients;
        _people = people;
    }

    public async Task<Result<TrainerWorkDto>> Handle(GetTrainerWorkQuery request, CancellationToken cancellationToken)
    {
        var gym = await _gyms.GetByIdAsync(request.GymId, cancellationToken);
        if (gym is null || !await _coaches.KnowsAsync(gym, request.TrainerId, cancellationToken))
            return Result.Failure<TrainerWorkDto>(GymErrors.TrainerNotFound);

        var work = await _clients.GetAsync(new CoachAtGym(request.GymId, request.TrainerId), cancellationToken);
        var people = await _people.GetProfilesAsync(work.Clients.Select(c => c.MemberId).ToList(), cancellationToken);

        return Result.Success(new TrainerWorkDto(
            work.SessionsThisMonth,
            work.Clients.Sum(c => c.SessionsLeft),
            work.Clients
                .Select(c => ToDto(c, people.GetValueOrDefault(c.MemberId)))
                .OrderBy(c => c.FirstName, StringComparer.CurrentCulture)
                .ToList()));
    }

    private static TrainerClientDto ToDto(CoachClient client, UserProfileInfo? person) => new(
        client.MemberId, person?.FirstName, person?.LastName, person?.PhoneNumber, person?.ProfilePhotoUrl, client.SessionsLeft);
}
