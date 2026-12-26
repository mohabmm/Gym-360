using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

internal sealed class UpdatePackageTemplateCommandHandler : ICommandHandler<UpdatePackageTemplateCommand>
{
    private readonly ISessionPackageTemplateRepository _templateRepository;
    private readonly IBillingUnitOfWork _unitOfWork;

    public UpdatePackageTemplateCommandHandler(
        ISessionPackageTemplateRepository templateRepository,
        IBillingUnitOfWork unitOfWork)
    {
        _templateRepository = templateRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(UpdatePackageTemplateCommand request, CancellationToken cancellationToken)
    {
        var template = await _templateRepository.GetByIdAsync(request.TemplateId, cancellationToken);
        // Another gym's template reads as not found, never as editable.
        if (template is null || template.GymId != request.GymId)
            return Result.Failure(new Error("Billing.PackageTemplateNotFound", "Package template not found."));

        template.Update(TermsAfter(request, template));
        SetShown(template, request.IsActive);

        _templateRepository.Update(template);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }

    // Fields the request leaves out keep their current value; the total follows the new terms.
    private static PackageTerms TermsAfter(UpdatePackageTemplateCommand request, SessionPackageTemplate template)
    {
        var sessionCount = request.SessionCount ?? template.SessionCount;
        var (pricePerSession, totalPrice) = PackagePricing.From(
            sessionCount,
            request.PricePerSession ?? template.PricePerSession.Amount,
            request.TotalPrice);
        return new PackageTerms(
            request.Name ?? template.Name,
            sessionCount,
            pricePerSession,
            totalPrice,
            ValidityAfter(request, template));
    }

    // "Valid for N days" could be changed but never removed: an emptied field arrived as "left out".
    private static int? ValidityAfter(UpdatePackageTemplateCommand request, SessionPackageTemplate template) =>
        request.ClearValidity ? null : request.ValidityDays ?? template.ValidityDays;

    private static void SetShown(SessionPackageTemplate template, bool? isActive)
    {
        if (isActive == true) template.Activate();
        else if (isActive == false) template.Deactivate();
    }
}
