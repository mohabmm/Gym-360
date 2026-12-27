using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

/// <summary>Packages as the desk's and the coach's lists show them, each with its member's name.</summary>
internal static class SessionPackageDtos
{
    public static async Task<List<SessionPackageDto>> WithMemberNamesAsync(
        this IUserDisplayLookup users, IReadOnlyCollection<SessionPackage> packages, CancellationToken cancellationToken)
    {
        // A package's member is the trainee's Identity user id. Someone unknown has no name.
        var names = await users.GetDisplayNamesAsync(
            packages.Select(p => p.MemberId).Distinct(), cancellationToken);

        return packages.Select(p => ToDto(p, names.GetValueOrDefault(p.MemberId)?.FullName)).ToList();
    }

    private static SessionPackageDto ToDto(SessionPackage p, string? memberName) => new(
        p.Id,
        p.GymId,
        p.TrainerId,
        p.MemberId,
        p.TemplateId,
        p.Name,
        p.TotalSessions,
        p.RemainingSessions,
        p.PricePerSession.Amount,
        p.TotalPrice.Amount,
        p.PricePerSession.Currency,
        p.Status.ToString(),
        p.ExpiresAt,
        p.UsageHistory.Select(u => new PackageUsageDto(
            u.Id,
            u.SessionId,
            u.UsedAt,
            u.UsageType.ToString())).ToList(),
        p.AssignedBy,
        p.CreatedAt,
        p.IsTrial,
        memberName);
}
