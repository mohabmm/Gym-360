using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Queries.LookupTraineeByPhone;

internal sealed class LookupTraineeByPhoneQueryHandler
    : IQueryHandler<LookupTraineeByPhoneQuery, TraineeLookupResponse>
{
    // "NotFound" suffix → ErrorStatusCodeMapper returns 404. Kept deliberately vague
    // (no "phone X belongs to nobody" leak) — staff only need to know there is no
    // existing member to re-link.
    private static readonly Error NotFound = new("User.NotFound", "No member found with this phone number or email.");

    private readonly IUserRepository _userRepository;

    public LookupTraineeByPhoneQueryHandler(IUserRepository userRepository)
    {
        _userRepository = userRepository;
    }

    public async Task<Result<TraineeLookupResponse>> Handle(
        LookupTraineeByPhoneQuery request,
        CancellationToken cancellationToken)
    {
        var byPhone = StillOpen(await ByPhoneAsync(request.Phone, cancellationToken));
        var user = byPhone ?? StillOpen(await ByEmailAsync(request.Email, cancellationToken));
        if (user is null || user.Role != UserRole.Trainee)
            return Result.Failure<TraineeLookupResponse>(NotFound);

        // One-Gym rule: a trainee holds at most one active membership. Surface its gym
        // (if any) so the re-link endpoint can reject an active-elsewhere trainee early.
        var activeGymId = user.GymMemberships
            .Where(m => m.IsActive && m.Role == UserRole.Trainee)
            .Select(m => (Guid?)m.GymId)
            .FirstOrDefault();

        return Result.Success(new TraineeLookupResponse
        {
            UserId = user.Id,
            FirstName = user.FirstName,
            LastName = user.LastName,
            Email = user.Email.Value,
            Phone = user.PhoneNumber.Value,
            FoundByEmail = byPhone is null,
            ActiveGymId = activeGymId,
            Gyms = user.GymMemberships.Select(m => m.GymId).ToList()
        });
    }

    /// <summary>A deleted account is not opened again: they are added as somebody new.</summary>
    private static User? StillOpen(User? holder) => holder is { Status: UserStatus.Deleted } ? null : holder;

    private async Task<User?> ByPhoneAsync(string typed, CancellationToken cancellationToken)
    {
        var phone = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(typed));
        return phone.IsSuccess ? await _userRepository.GetByPhoneAsync(phone.Value, cancellationToken) : null;
    }

    private async Task<User?> ByEmailAsync(string? typed, CancellationToken cancellationToken)
    {
        var email = Email.Create(typed?.Trim() ?? "");
        return email.IsSuccess ? await _userRepository.GetByEmailAsync(email.Value, cancellationToken) : null;
    }
}
