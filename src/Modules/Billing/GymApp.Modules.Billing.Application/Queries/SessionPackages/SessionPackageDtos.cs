using GymApp.Modules.Billing.Application.DTOs;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.SessionPackages;

/// <summary>Packages as the desk's and the coach's lists show them, each with its member's and its coach's name.</summary>
internal static class SessionPackageDtos
{
    public static async Task<List<SessionPackageDto>> WithNamesAsync(
        this IUserDisplayLookup users, IReadOnlyCollection<SessionPackage> packages, CancellationToken cancellationToken)
    {
        // Members and coaches are Identity user ids. Someone unknown has no name.
        var names = await users.GetDisplayNamesAsync(
            packages.SelectMany(p => new[] { p.MemberId, p.TrainerId }).Distinct(), cancellationToken);

        return packages.Select(p => ToDto(p, id => names.GetValueOrDefault(id)?.FullName)).ToList();
    }

    private static SessionPackageDto ToDto(SessionPackage p, Func<Guid, string?> nameOf) => new(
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
        nameOf(p.MemberId),
        nameOf(p.TrainerId));
}
