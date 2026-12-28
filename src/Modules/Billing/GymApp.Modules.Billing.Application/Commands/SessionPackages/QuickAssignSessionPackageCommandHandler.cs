using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.SessionPackages;

internal sealed class QuickAssignSessionPackageCommandHandler
    : ICommandHandler<QuickAssignSessionPackageCommand, Guid>
{
    private readonly PackageSaleRules _rules;
    private readonly SaleBook _book;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IBillingUnitOfWork _unitOfWork;

    public QuickAssignSessionPackageCommandHandler(
        PackageSaleRules rules,
        SaleBook book,
        IFeatureFlagService featureFlags,
        IBillingUnitOfWork unitOfWork)
    {
        _rules = rules;
        _book = book;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<Guid>> Handle(QuickAssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        var gate = await CheckFeaturesAsync(request, cancellationToken);
        if (gate.IsFailure)
            return Result.Failure<Guid>(gate.Error);

        var people = await _rules.CheckPeopleAsync(ParticipantsOf(request), cancellationToken);
        if (people.IsFailure)
            return Result.Failure<Guid>(people.Error);

        var alreadySold = await FindRepeatedSaleAsync(request, cancellationToken);
        if (alreadySold is not null)
            return Result.Success(alreadySold.Id);

        var allowed = await CheckMemberCanTakeItAsync(request, cancellationToken);
        return allowed.IsFailure
            ? Result.Failure<Guid>(allowed.Error)
            : await SellAsync(request, cancellationToken);
    }

    private async Task<Result<Guid>> SellAsync(QuickAssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        // While pt.auto_expiry is off (default) packages never expire, so none gets an expiry date.
        var expiresAt = await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtAutoExpiry, cancellationToken)
            ? request.ExpiresAt
            : null;

        var totalAmount = request.TotalPrice ?? 0m;
        var total = Money.Create(totalAmount);

        // No FK between session_packages.TemplateId and session_package_templates,
        // so quick-assign passes Guid.Empty to mean "ad-hoc, no template".
        var package = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = request.GymId,
            TrainerId = request.TrainerId,
            MemberId = request.MemberId,
            TemplateId = Guid.Empty,
            Name = PackageName(request, totalAmount),
            TotalSessions = request.SessionCount,
            PricePerSession = PricePerSession(totalAmount, request.SessionCount),
            TotalPrice = total,
            AssignedBy = request.AssignedBy,
            ExpiresAt = expiresAt,
            IsTrial = request.IsTrial
        });

        // The money is written with the package, so revenue dashboards, member payment history and
        // trainer earnings reflect the sale in the same transaction.
        var paid = await _book.AddMoneyForAsync(package, request.PaymentMethod, cancellationToken);
        if (paid.IsFailure)
            return Result.Failure<Guid>(paid.Error);

        await _book.AddPackageAsync(package, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(package.Id);
    }

    /// <summary>
    /// What makes two quick-assign sales to the same member with the same coach the same sale:
    /// the same number of sessions, the same trial flag and the same total price.
    /// </summary>
    private sealed record SaleTerms(int SessionCount, bool IsTrial, decimal TotalPrice)
    {
        public static SaleTerms Of(QuickAssignSessionPackageCommand request) =>
            new(request.SessionCount, request.IsTrial, decimal.Round(request.TotalPrice ?? 0m, 2));

        public static SaleTerms Of(SessionPackage package) =>
            new(package.TotalSessions, package.IsTrial, package.TotalPrice.Amount);
    }

    /// <summary>
    /// The package this very sale already created minutes ago (the desk repeating it after a
    /// timeout), see <see cref="RepeatedSale"/>. Looked up before the member rules, so a repeated
    /// trial is answered with the trial already saved instead of "trial already used".
    /// </summary>
    private Task<SessionPackage?> FindRepeatedSaleAsync(
        QuickAssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        var asked = SaleTerms.Of(request);
        return _rules.FindRepeatAsync(
            ParticipantsOf(request),
            // A package sold from a template is another kind of sale, whatever its size and price.
            sold => sold.TemplateId == Guid.Empty && SaleTerms.Of(sold) == asked,
            cancellationToken);
    }

    /// <summary>One free trial per member, and one coach at a time.</summary>
    private async Task<Result> CheckMemberCanTakeItAsync(
        QuickAssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        if (await HasUsedTrialAsync(request, cancellationToken))
            return Result.Failure(BillingErrors.TrialAlreadyUsed);

        return await IsBlockedByCurrentPackageAsync(request, cancellationToken)
            ? Result.Failure(BillingErrors.CoachAlreadyAssigned)
            : Result.Success();
    }

    private async Task<bool> HasUsedTrialAsync(
        QuickAssignSessionPackageCommand request, CancellationToken cancellationToken) =>
        request.IsTrial
        && await _rules.HasUsedTrialAsync(ParticipantsOf(request), cancellationToken);

    /// <summary>
    /// One coach at a time: a member whose current package still has sessions left can renew with
    /// the same coach, but cannot be given another coach until those sessions are used (or expire).
    /// A free trial is for a member with no sessions left at all, so any current package blocks it.
    /// </summary>
    private Task<bool> IsBlockedByCurrentPackageAsync(
        QuickAssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        var asked = ParticipantsOf(request);
        return request.IsTrial
            ? _rules.HasSessionsLeftAsync(asked, cancellationToken)
            : _rules.HasOtherCoachAsync(asked, cancellationToken);
    }

    private static PackageParticipants ParticipantsOf(QuickAssignSessionPackageCommand request) =>
        new(request.GymId, request.MemberId, request.TrainerId);

    // Free desk-assigned sessions are labelled as such so staff and the coach can tell them apart.
    private static string PackageName(QuickAssignSessionPackageCommand request, decimal totalAmount) =>
        (request.IsTrial, totalAmount > 0m) switch
        {
            (true, _) => $"Trial: {request.SessionCount} free sessions",
            (false, false) => $"Free: {request.SessionCount} sessions",
            _ => $"Custom: {request.SessionCount} sessions"
        };

    /// <summary>
    /// Caller supplies the lump-sum package price; per-session is derived so trainer-earnings
    /// views that read pricePerSession still work.
    /// </summary>
    private static Money PricePerSession(decimal totalAmount, int sessionCount) =>
        Money.Create(sessionCount > 0 ? totalAmount / sessionCount : 0m);

    private async Task<Result> CheckFeaturesAsync(QuickAssignSessionPackageCommand request, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        return await IsTrialSwitchedOffAsync(request, cancellationToken)
            ? Result.Failure(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtTrialSessions))
            : Result.Success();
    }

    private async Task<bool> IsTrialSwitchedOffAsync(
        QuickAssignSessionPackageCommand request, CancellationToken cancellationToken) =>
        request.IsTrial
        && !await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtTrialSessions, cancellationToken);
}
