using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

/// <summary>Takes a package added by mistake off the gym's price list. One that was sold is hidden instead.</summary>
public sealed record DeletePackageTemplateCommand(Guid GymId, Guid TemplateId) : ICommand;
