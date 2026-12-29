using GymApp.Modules.Billing.Shared;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Application.Abstractions;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

internal sealed class CreatePackageTemplateCommandHandler : ICommandHandler<CreatePackageTemplateCommand, Guid>
{
    private readonly ISessionPackageTemplateRepository _templateRepository;
    private readonly IGymPlanService _gymPlanService;
    private readonly IBillingUnitOfWork _unitOfWork;

    public CreatePackageTemplateCommandHandler(
        ISessionPackageTemplateRepository templateRepository,
        IGymPlanService gymPlanService,
        IBillingUnitOfWork unitOfWork)
    {
        _templateRepository = templateRepository;
        _gymPlanService = gymPlanService;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<Guid>> Handle(CreatePackageTemplateCommand request, CancellationToken cancellationToken)
    {
        bool isEnabled = await _gymPlanService.IsFeatureEnabledAsync(
            request.GymId, "session_packages", cancellationToken);

        if (!isEnabled)
        {
            string currentPlan = await _gymPlanService.GetPlanCodeAsync(request.GymId, cancellationToken);
            return Result.Failure<Guid>(PlanErrors.FeatureNotAvailable("session_packages", currentPlan, "Pro"));
        }

        var (pricePerSession, totalPrice) = PackagePricing.From(
            request.SessionCount, request.PricePerSession, request.TotalPrice);

        var template = SessionPackageTemplate.Create(new SessionPackageTemplateDetails
        {
            GymId = request.GymId,
            Name = request.Name,
            SessionCount = request.SessionCount,
            PricePerSession = pricePerSession,
            TotalPrice = totalPrice,
            ValidityDays = request.ValidityDays
        });

        if (await SameOneOfferedAsync(template, cancellationToken) is { } offered)
            return Result.Success(offered.Id);

        await _templateRepository.AddAsync(template, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(template.Id);
    }

    /// <summary>
    /// A package the gym already offers, the same in everything: the desk pressed "add" again because
    /// the first answer never came. Two of them side by side help nobody.
    /// </summary>
    private async Task<SessionPackageTemplate?> SameOneOfferedAsync(
        SessionPackageTemplate wanted, CancellationToken cancellationToken) =>
        (await _templateRepository.GetByGymIdAsync(wanted.GymId, includeInactive: false, cancellationToken))
        .FirstOrDefault(t => TermsOf(t) == TermsOf(wanted));

    // The price of one session is worked out from the total, and is rounded once it is saved.
    private static (string, int, decimal, int?) TermsOf(SessionPackageTemplate t) =>
        (t.Name.Trim(), t.SessionCount, decimal.Round(t.TotalPrice.Amount, 2), t.ValidityDays);
}
