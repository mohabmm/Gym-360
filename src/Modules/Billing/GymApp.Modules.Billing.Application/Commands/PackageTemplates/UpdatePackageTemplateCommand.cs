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
    decimal? TotalPrice = null) : ICommand;
