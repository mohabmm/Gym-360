using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

internal sealed class DeletePackageTemplateCommandHandler : ICommandHandler<DeletePackageTemplateCommand>
{
    private readonly ISessionPackageTemplateRepository _templates;
    private readonly ISessionPackageRepository _packages;
    private readonly IBillingUnitOfWork _unitOfWork;

    public DeletePackageTemplateCommandHandler(
        ISessionPackageTemplateRepository templates, ISessionPackageRepository packages, IBillingUnitOfWork unitOfWork)
    {
        _templates = templates;
        _packages = packages;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(DeletePackageTemplateCommand request, CancellationToken cancellationToken)
    {
        var template = await _templates.GetByIdAsync(request.TemplateId, cancellationToken);
        if (template is null || template.GymId != request.GymId)
            return Result.Failure(BillingErrors.TemplateNotFound);

        var sold = await _packages.GetByGymAsync(request.GymId, cancellationToken);
        if (sold.Any(p => p.TemplateId == template.Id))
            return Result.Failure(BillingErrors.TemplateWasSold);

        _templates.Remove(template);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }
}
