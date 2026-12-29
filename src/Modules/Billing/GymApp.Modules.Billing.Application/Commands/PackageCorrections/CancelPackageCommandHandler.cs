using GymApp.Common.Application.Errors;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.PackageCorrections;

internal sealed class CancelPackageCommandHandler : ICommandHandler<CancelPackageCommand, Guid>
{
    private readonly PackageTill _till;
    private readonly ISessionReviewLookup _sessions;
    private readonly IIntegrationEventPublisher _notices;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IBillingUnitOfWork _unitOfWork;

    public CancelPackageCommandHandler(
        PackageTill till,
        ISessionReviewLookup sessions,
        IIntegrationEventPublisher notices,
        IFeatureFlagService featureFlags,
        IBillingUnitOfWork unitOfWork)
    {
        _till = till;
        _sessions = sessions;
        _notices = notices;
        _featureFlags = featureFlags;
        _unitOfWork = unitOfWork;
    }

    public Task<Result<Guid>> Handle(CancelPackageCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<Guid>> HandleOnceAsync(CancelPackageCommand request, CancellationToken cancellationToken)
    {
        var (gymId, packageId, _) = request.Package;
        if (!await _featureFlags.IsEnabledAsync(gymId, FeatureKeys.PtPackages, cancellationToken))
            return Result.Failure<Guid>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtPackages));

        var account = await _till.OpenAsync(gymId, packageId, cancellationToken);
        if (account is null)
            return Result.Failure<Guid>(BillingErrors.PackageNotFound);

        // Pressed twice at once: this press may see the package as it was and the money as it is now.
        if (account.Package.Status == PackageStatus.Cancelled || IsGivenBack(account, request))
            return AnswerRepeat(account, request);

        var check = await CheckAsync(account.Package, request, cancellationToken);
        return check.IsFailure
            ? Result.Failure<Guid>(check.Error)
            : await CancelAsync(account, request, cancellationToken);
    }

    /// <summary>The same cancel sent again (pressed twice, or its answer was lost) is answered as done; another one is not.</summary>
    private static Result<Guid> AnswerRepeat(PackageAccount account, CancelPackageCommand request)
    {
        var isTheSame = request.GivenBack is not null
            ? IsGivenBack(account, request)
            : account.Package.CancelledBy == request.Package.StaffId && account.Package.CancelReason == request.Reason.Trim();
        return isTheSame
            ? Result.Success(account.Package.Id)
            : Result.Failure<Guid>(BillingErrors.PackageAlreadyCancelled);
    }

    /// <summary>The money goes back in the same save as the cancel: where it is written down, the cancel is done.</summary>
    private static bool IsGivenBack(PackageAccount account, CancelPackageCommand request) =>
        request.GivenBack is { } back && account.Find(back.PaymentId) is { IsGivenBack: true };

    private async Task<Result> CheckAsync(SessionPackage package, CancelPackageCommand request, CancellationToken cancellationToken)
    {
        if (request.SessionsLeft is { } shown && shown != package.RemainingSessions)
            return Result.Failure(BillingErrors.PackageSessionsChanged);

        var counted = package.UsageHistory.Select(u => u.SessionId).ToList();
        var justRecorded = await _sessions.JustRecordedAsync(
            new PackageParticipants(package.GymId, package.MemberId, package.TrainerId), cancellationToken);
        // The money to give back was worked out without them.
        if (justRecorded.Except(counted).Any())
            return Result.Failure(BillingErrors.PackageSessionsChanged);

        // Whether that session counts decides what is left and what is owed.
        return await _sessions.AnyWaitingAsync(counted, cancellationToken)
            ? Result.Failure(BillingErrors.SessionUnderReview)
            : Result.Success();
    }

    private async Task<Result<Guid>> CancelAsync(
        PackageAccount account, CancelPackageCommand request, CancellationToken cancellationToken)
    {
        var staffId = request.Package.StaffId;
        var cancelled = account.Package.Cancel(new PackageCorrection(request.Reason.Trim(), staffId));
        if (cancelled.IsFailure)
            return Result.Failure<Guid>(cancelled.Error);

        if (request.GivenBack is { } money)
        {
            var givenBack = await _till.GiveBackAsync(account, new MoneyEntry(money, staffId), cancellationToken);
            if (givenBack.IsFailure)
                return givenBack;
        }

        PackageClosedPublisher.EnqueueIfClosed(_notices, account.Package);
        PackageCancelledPublisher.Enqueue(_notices, account.Package, request.GivenBack?.Amount ?? 0m);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(account.Package.Id);
    }
}
