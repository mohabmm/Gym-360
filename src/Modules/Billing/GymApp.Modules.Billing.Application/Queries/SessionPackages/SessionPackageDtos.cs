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

    private static SessionPackageDto ToDto(SessionPackage p, Func<Guid, string?> nameOf) => new()
    {
        Id = p.Id,
        GymId = p.GymId,
        TrainerId = p.TrainerId,
        MemberId = p.MemberId,
        TemplateId = p.TemplateId,
        Name = p.Name,
        TotalSessions = p.TotalSessions,
        RemainingSessions = p.RemainingSessions,
        PricePerSession = p.PricePerSession.Amount,
        TotalPrice = p.TotalPrice.Amount,
        Currency = p.PricePerSession.Currency,
        Status = p.Status.ToString(),
        ExpiresAt = p.ExpiresAt,
        UsageHistory = p.UsageHistory.Select(u => new PackageUsageDto(
            u.Id,
            u.SessionId,
            u.UsedAt,
            u.UsageType.ToString())).ToList(),
        AssignedBy = p.AssignedBy,
        CreatedAt = p.CreatedAt,
        IsTrial = p.IsTrial,
        FinishedAt = p.ExhaustedAt,
        CancelledSessions = p.CancelledSessions,
        CancelledAt = p.CancelledAt,
        MemberName = nameOf(p.MemberId),
        TrainerName = nameOf(p.TrainerId),
    };
}
