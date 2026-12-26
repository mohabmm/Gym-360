using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.IntegrationEvents;

namespace GymApp.Modules.Billing.Application.Commands.PackageInterests;

internal sealed class ExpressPackageInterestCommandHandler
    : ICommandHandler<ExpressPackageInterestCommand, PackageInterestReceipt>
{
    private readonly ISessionPackageRepository _packages;
    private readonly IPackageInterestRepository _interests;
    private readonly ISessionPackageTemplateRepository _templates;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly IDateTimeProvider _clock;
    private readonly IBillingUnitOfWork _unitOfWork;

    public ExpressPackageInterestCommandHandler(
        ISessionPackageRepository packages,
        IPackageInterestRepository interests,
        ISessionPackageTemplateRepository templates,
        IFeatureFlagService featureFlags,
        IIntegrationEventPublisher integrationEvents,
        IDateTimeProvider clock,
        IBillingUnitOfWork unitOfWork)
    {
        _packages = packages;
        _interests = interests;
        _templates = templates;
        _featureFlags = featureFlags;
        _integrationEvents = integrationEvents;
        _clock = clock;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<PackageInterestReceipt>> Handle(
        ExpressPackageInterestCommand request, CancellationToken cancellationToken)
    {
        var gate = await PackageInterestGate.CheckAsync(_featureFlags, request.GymId, cancellationToken);
        if (gate.IsFailure)
            return Result.Failure<PackageInterestReceipt>(gate.Error);

        var package = await _packages.GetByIdAsync(request.SourcePackageId, cancellationToken);
        if (!IsMembersPackage(package, request))
            return Result.Failure<PackageInterestReceipt>(BillingErrors.PackageNotFound);

        var pick = await PickedTemplateAsync(request, cancellationToken);
        if (pick.IsFailure)
            return Result.Failure<PackageInterestReceipt>(pick.Error);

        var pending = await PendingPackageInterest.FindAsync(
            _interests, _packages, new PackageOwner(request.GymId, request.MemberId), cancellationToken);
        return pending is null
            ? await CreateLeadAsync(package!, pick.Value, cancellationToken)
            : await RepickAsync(pending, pick.Value, cancellationToken);
    }

    private static bool IsMembersPackage(SessionPackage? package, ExpressPackageInterestCommand request) =>
        package is { } p && p.GymId == request.GymId && p.MemberId == request.MemberId;

    /// <summary>The gym package the member picked: null when none; a failure when it isn't offered.</summary>
    private async Task<Result<SessionPackageTemplate?>> PickedTemplateAsync(
        ExpressPackageInterestCommand request, CancellationToken cancellationToken)
    {
        if (request.TemplateId is not { } templateId)
            return Result.Success<SessionPackageTemplate?>(null);

        var template = await _templates.GetByIdAsync(templateId, cancellationToken);
        return template is { IsActive: true } offered && offered.GymId == request.GymId
            ? Result.Success<SessionPackageTemplate?>(offered)
            : Result.Failure<SessionPackageTemplate?>(BillingErrors.PackageInterestTemplateUnavailable);
    }

    /// <summary>
    /// Same lead; a new pick replaces the old one so the desk sees the latest choice. The pending
    /// lead was found read-only, so it is loaded again tracked before it changes.
    /// </summary>
    private async Task<Result<PackageInterestReceipt>> RepickAsync(
        PackageInterest pending, SessionPackageTemplate? template, CancellationToken cancellationToken)
    {
        var receipt = Result.Success(new PackageInterestReceipt(pending.Id, AlreadyPending: true));
        if (template is null || pending.RequestedTemplateId == template.Id)
            return receipt;

        var tracked = await _interests.GetByIdAsync(pending.Id, cancellationToken);
        if (tracked is not null && tracked.ChoosePackage(template).IsSuccess)
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        return receipt;
    }

    private async Task<Result<PackageInterestReceipt>> CreateLeadAsync(
        SessionPackage package, SessionPackageTemplate? template, CancellationToken cancellationToken)
    {
        var interest = PackageInterest.ForPackage(package, _clock.UtcNow);
        if (template is not null)
            interest.ChoosePackage(template);
        await _interests.AddAsync(interest, cancellationToken);
        _integrationEvents.Enqueue(new PackageInterestCreatedIntegrationEvent(
            interest.Id,
            interest.GymId,
            interest.MemberId,
            interest.TrainerId,
            interest.Source.ToString(),
            interest.RecommendedSessions,
            interest.RequestedSessions,
            interest.RequestedPackageName));
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(new PackageInterestReceipt(interest.Id, AlreadyPending: false));
    }
}

/// <summary>When each package the member bought was created (free sessions from the desk are not a purchase): a lead before one of these is converted.</summary>
internal static class PaidPackageDates
{
    public static async Task<IReadOnlyList<DateTime>> ForMemberAsync(
        ISessionPackageRepository packages, PackageOwner owner, CancellationToken cancellationToken)
    {
        var all = await packages.GetByMemberAsync(owner.GymId, owner.MemberId, cancellationToken);
        return PackagePurchase.PurchaseDates(all);
    }
}
