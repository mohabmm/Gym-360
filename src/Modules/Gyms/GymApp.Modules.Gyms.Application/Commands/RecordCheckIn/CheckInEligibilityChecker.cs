using GymApp.Common.Application.Abstractions;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Application.Services;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Modules.Gyms.Application.Commands.RecordCheckIn;

/// <summary>
/// Resolves which member a check-in request is for (direct id, QR token or member number)
/// and verifies the member may check in today (still on the gym's roster, not frozen, not
/// already checked in).
/// </summary>
internal sealed class CheckInEligibilityChecker
{
    private readonly IGymMemberDirectory _memberDirectory;
    private readonly IGymMemberRepository _gymMemberRepository;
    private readonly ICheckInRepository _checkInRepository;
    private readonly IDateTimeProvider _clock;

    public CheckInEligibilityChecker(
        IGymMemberDirectory memberDirectory,
        IGymMemberRepository gymMemberRepository,
        ICheckInRepository checkInRepository,
        IDateTimeProvider clock)
    {
        _memberDirectory = memberDirectory;
        _gymMemberRepository = gymMemberRepository;
        _checkInRepository = checkInRepository;
        _clock = clock;
    }

    public async Task<Result<Guid>> ResolveEligibleMemberAsync(
        Gym gym, RecordCheckInCommand request, CancellationToken cancellationToken)
    {
        // Resolve member ID based on check-in method
        var memberId = await ResolveMemberIdAsync(request, cancellationToken);
        if (memberId is null)
            return Result.Failure<Guid>(GymErrors.InvalidCheckIn);

        // Removing a member takes them off the gym's roster but keeps their member number
        // (so adding them back restores it). Without this check the number and the QR code
        // went on checking the removed member in.
        if (!gym.MemberIds.Contains(new MemberId(memberId.Value)))
            return Result.Failure<Guid>(GymErrors.MemberNotOnRoster);

        var gymMember = await _gymMemberRepository.GetAsync(request.GymId, memberId.Value, cancellationToken);
        if (gymMember?.IsFrozen == true)
            return Result.Failure<Guid>(GymErrors.MemberFrozen);

        var latestCheckIn = await _checkInRepository.GetLatestForMemberAsync(
            request.GymId, memberId.Value, cancellationToken);

        // "Already checked in today" is the gym's own day (Cairo), not the UTC day: the UTC date
        // only changes at 02:00/03:00 Cairo time, so a member in at 01:00 was let in again after
        // that, and one in late in the evening was refused just after midnight.
        if (latestCheckIn is not null && GymCalendar.IsSameLocalDay(latestCheckIn.CheckedInAt, _clock.UtcNow))
            return Result.Failure<Guid>(GymErrors.DuplicateCheckIn);

        return Result.Success(memberId.Value);
    }

    private async Task<Guid?> ResolveMemberIdAsync(RecordCheckInCommand request, CancellationToken cancellationToken)
    {
        if (request.MemberId.HasValue)
            return request.MemberId.Value;

        var memberNumber = MemberNumberFrom(request);
        if (memberNumber is null)
            return null;

        return await _memberDirectory.FindMemberIdByNumberAsync(request.GymId, memberNumber, cancellationToken);
    }

    // A QR token carries the member number; it wins over a typed member number.
    private static string? MemberNumberFrom(RecordCheckInCommand request)
    {
        if (!string.IsNullOrWhiteSpace(request.QrToken))
            return request.QrToken.Trim();

        if (!string.IsNullOrWhiteSpace(request.MemberNumber))
            return request.MemberNumber;

        return null;
    }
}
