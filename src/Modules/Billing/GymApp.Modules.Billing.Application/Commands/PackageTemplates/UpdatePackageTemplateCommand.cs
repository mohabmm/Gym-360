using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

public sealed record UpdatePackageTemplateCommand(
    Guid TemplateId,
    Guid GymId,
    string? Name,
    int? SessionCount,
    decimal? PricePerSession,
    bool? IsActive,
    int? ValidityDays = null,
    decimal? TotalPrice = null) : ICommand
{
    /// <summary>
    /// True removes the template's validity limit. Leaving <see cref="ValidityDays"/> out keeps
    /// the current value (older apps), so "no limit" needs its own switch.
    /// </summary>
    public bool ClearValidity { get; init; }
}
