using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Modules.Identity.Application.Queries.GetMyConsents;

internal sealed class GetMyConsentsQueryHandler
    : IQueryHandler<GetMyConsentsQuery, IReadOnlyList<UserConsentResponse>>
{
    private readonly IUserConsentRepository _consentRepository;

    public GetMyConsentsQueryHandler(IUserConsentRepository consentRepository)
    {
        _consentRepository = consentRepository;
    }

    public async Task<Result<IReadOnlyList<UserConsentResponse>>> Handle(
        GetMyConsentsQuery request,
        CancellationToken cancellationToken)
    {
        var consents = await _consentRepository.GetByUserIdAsync(request.UserId, cancellationToken);

        IReadOnlyList<UserConsentResponse> response = consents
            .Select(c => new UserConsentResponse(
                c.Id,
                c.UserId,
                c.ConsentType,
                c.IsGranted,
                c.WithdrawnAt ?? c.GrantedAt,
                c.ConsentText))
            .ToList();

        return Result.Success(response);
    }
}
