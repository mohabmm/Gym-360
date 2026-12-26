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
        var (pricePerSession, totalPrice) = PriceAfter(request, template);
        return new PackageTerms(
            request.Name ?? template.Name,
            sessionCount,
            pricePerSession,
            totalPrice,
            ValidityAfter(request, template));
    }

    // The total the desk typed (2000 for 12) is not the rounded per-session price times 12 (2000.04),
    // so an edit that changes neither size nor price, like hiding the package, must not work it out again.
    private static (Money PricePerSession, Money TotalPrice) PriceAfter(
        UpdatePackageTemplateCommand request, SessionPackageTemplate template)
    {
        var sessionCount = request.SessionCount ?? template.SessionCount;
        var pricePerSession = request.PricePerSession ?? template.PricePerSession.Amount;
        var isSamePrice = request.TotalPrice is null
            && sessionCount == template.SessionCount
            && pricePerSession == template.PricePerSession.Amount;

        return isSamePrice
            ? (template.PricePerSession, template.TotalPrice)
            : PackagePricing.From(sessionCount, pricePerSession, request.TotalPrice);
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
