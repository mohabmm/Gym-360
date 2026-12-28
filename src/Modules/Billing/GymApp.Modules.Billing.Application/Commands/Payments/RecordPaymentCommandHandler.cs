using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.SessionPackages;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Errors;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Shared;

namespace GymApp.Modules.Billing.Application.Commands.Payments;

internal sealed class RecordPaymentCommandHandler : ICommandHandler<RecordPaymentCommand, Guid>
{
    private readonly PackageSaleRules _rules;
    private readonly SaleBook _book;
    private readonly IGymPlanService _gymPlanService;
    private readonly IBillingUnitOfWork _unitOfWork;

    public RecordPaymentCommandHandler(
        PackageSaleRules rules,
        SaleBook book,
        IGymPlanService gymPlanService,
        IBillingUnitOfWork unitOfWork)
    {
        _rules = rules;
        _book = book;
        _gymPlanService = gymPlanService;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<Guid>> Handle(RecordPaymentCommand request, CancellationToken cancellationToken)
    {
        bool isEnabled = await _gymPlanService.IsFeatureEnabledAsync(
            request.GymId, "payment_recording", cancellationToken);

        if (!isEnabled)
        {
            string currentPlan = await _gymPlanService.GetPlanCodeAsync(request.GymId, cancellationToken);
            return Result.Failure<Guid>(PlanErrors.FeatureNotAvailable("payment_recording", currentPlan, "Starter"));
        }

        if (SaleBook.ReadMethod(request.PaymentMethod) is not { } method)
            return Result.Failure<Guid>(BillingErrors.InvalidPaymentMethod);

        if (!Enum.TryParse<PaymentPurpose>(request.Purpose, true, out var purpose) || !Enum.IsDefined(purpose))
            return Result.Failure<Guid>(BillingErrors.InvalidPurpose);

        if (await AlreadyRecordedAsync(request, cancellationToken) is { } recorded)
            return Result.Success(recorded);

        var member = await _rules.CheckMemberAsync(MemberOf(request), cancellationToken);
        if (member.IsFailure)
            return Result.Failure<Guid>(member.Error);

        return IsForNewSessions(request, purpose)
            ? await SellSessionsAsync(request, method, cancellationToken)
            : await RecordAsync(request, method, purpose, cancellationToken);
    }

    /// <summary>The same payment sent again because its answer never reached the desk.</summary>
    private async Task<Guid?> AlreadyRecordedAsync(RecordPaymentCommand request, CancellationToken cancellationToken) =>
        request.PaymentId is { } id && await _book.HasPaymentAsync(MemberOf(request), id, cancellationToken) ? id : null;

    private async Task<Result<Guid>> RecordAsync(
        RecordPaymentCommand request, PaymentMethod method, PaymentPurpose purpose, CancellationToken cancellationToken)
    {
        if (purpose == PaymentPurpose.SessionPackage
            && request.ReferenceId is { } packageId
            && !await _rules.IsTheirPackageAsync(MemberOf(request), packageId, cancellationToken))
            return Result.Failure<Guid>(BillingErrors.PackageNotFound);

        var payment = Payment.Create(new PaymentDetails
        {
            Id = request.PaymentId,
            GymId = request.GymId,
            MemberId = request.MemberId,
            Amount = Money.Create(request.Amount),
            PaymentMethod = method,
            Purpose = purpose,
            ReceiptNumber = ReceiptNumber.New(DateTime.UtcNow),
            RecordedBy = request.RecordedBy,
            ReferenceId = request.ReferenceId
        });

        await _book.AddPaymentAsync(payment, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(payment.Id);
    }

    /// <summary>
    /// The desk charges a member for sessions with a coach in one step: the package is created with
    /// its payment, under the same rules as any other sale (one coach at a time, and the same sale
    /// repeated after a timeout is the first one again).
    /// </summary>
    private async Task<Result<Guid>> SellSessionsAsync(
        RecordPaymentCommand request, PaymentMethod method, CancellationToken cancellationToken)
    {
        var asked = new PackageParticipants(request.GymId, request.MemberId, request.TrainerId!.Value);
        var people = await _rules.CheckPeopleAsync(asked, cancellationToken);
        if (people.IsFailure)
            return Result.Failure<Guid>(people.Error);

        var repeated = await _rules.FindRepeatAsync(asked, sold => IsSameSale(sold, request), cancellationToken);
        if (repeated is not null)
        {
            return await _book.PaymentForAsync(repeated, cancellationToken) is { } paid
                ? Result.Success(paid.Id)
                : await RecordAsync(request with { ReferenceId = repeated.Id }, method, PaymentPurpose.SessionPackage, cancellationToken);
        }

        if (await _rules.HasOtherCoachAsync(asked, cancellationToken))
            return Result.Failure<Guid>(BillingErrors.CoachAlreadyAssigned);

        var package = NewPackage(request);
        var payment = await _book.AddMoneyForAsync(package, request.PaymentMethod, cancellationToken);
        if (payment.IsFailure)
            return Result.Failure<Guid>(payment.Error);

        await _book.AddPackageAsync(package, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(payment.Value);
    }

    private static bool IsSameSale(SessionPackage sold, RecordPaymentCommand request) =>
        sold.TemplateId == Guid.Empty
        && !sold.IsTrial
        && sold.TotalSessions == request.SessionCount
        && sold.TotalPrice.Amount == decimal.Round(request.Amount, 2);

    // PricePerSession comes from Amount/SessionCount so trainer earnings + remaining sessions
    // are correct downstream.
    private static SessionPackage NewPackage(RecordPaymentCommand request)
    {
        var sessionCount = request.SessionCount!.Value;
        return SessionPackage.Create(new SessionPackageDetails
        {
            GymId = request.GymId,
            TrainerId = request.TrainerId!.Value,
            MemberId = request.MemberId,
            TemplateId = Guid.Empty,
            Name = $"Custom: {sessionCount} sessions",
            TotalSessions = sessionCount,
            PricePerSession = Money.Create(request.Amount / sessionCount),
            TotalPrice = Money.Create(request.Amount),
            AssignedBy = request.RecordedBy,
            ExpiresAt = null
        });
    }

    private static PackageOwner MemberOf(RecordPaymentCommand request) => new(request.GymId, request.MemberId);

    /// <summary>A payment for sessions that names no package but a coach and a number of sessions.</summary>
    private static bool IsForNewSessions(RecordPaymentCommand request, PaymentPurpose purpose) =>
        purpose == PaymentPurpose.SessionPackage
        && !request.ReferenceId.HasValue
        && request.TrainerId.HasValue
        && request.SessionCount is > 0;
}
