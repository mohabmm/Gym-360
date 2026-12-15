using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Queries.GetMyConsents;

public sealed record GetMyConsentsQuery(Guid UserId) : IQuery<IReadOnlyList<UserConsentResponse>>;

public sealed record UserConsentResponse(
    Guid Id,
    Guid UserId,
    string ConsentType,
    bool IsGranted,
    DateTime ConsentedAt,
    string ConsentText);
