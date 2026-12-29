using GymApp.Common.Application.Errors;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.PackagePayments;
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
    private readonly PackageTill _till;
    private readonly IGymPlanService _gymPlanService;
    private readonly IBillingUnitOfWork _unitOfWork;

    public RecordPaymentCommandHandler(
        PackageSaleRules rules,
        SaleBook book,
        PackageTill till,
        IGymPlanService gymPlanService,
        IBillingUnitOfWork unitOfWork)
    {
        _rules = rules;
        _book = book;
        _till = till;
        _gymPlanService = gymPlanService;
        _unitOfWork = unitOfWork;
    }

    public Task<Result<Guid>> Handle(RecordPaymentCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<Guid>> HandleOnceAsync(RecordPaymentCommand request, CancellationToken cancellationToken)
    {
        var plan = await CheckPlanAsync(request.GymId, cancellationToken);
        if (plan.IsFailure)
            return Result.Failure<Guid>(plan.Error);

        if (SaleBook.ReadMethod(request.PaymentMethod) is not { } method)
            return Result.Failure<Guid>(BillingErrors.InvalidPaymentMethod);

        if (ReadPurpose(request.Purpose) is not { } purpose)
            return Result.Failure<Guid>(BillingErrors.InvalidPurpose);

        if (await AlreadyRecordedAsync(request, cancellationToken) is { } recorded)
            return Result.Success(recorded);

        var member = await _rules.CheckMemberAsync(MemberOf(request), cancellationToken);
        if (member.IsFailure)
            return Result.Failure<Guid>(member.Error);

        if (IsForNewSessions(request, purpose))
            return await SellSessionsAsync(request, cancellationToken);

        return PackagePaidFor(request, purpose) is { } packageId
            ? await RecordForPackageAsync(request, packageId, cancellationToken)
            : await RecordAsync(request, method, purpose, cancellationToken);
    }

    private async Task<Result> CheckPlanAsync(Guid gymId, CancellationToken cancellationToken)
    {
        if (await _gymPlanService.IsFeatureEnabledAsync(gymId, "payment_recording", cancellationToken))
            return Result.Success();

        string currentPlan = await _gymPlanService.GetPlanCodeAsync(gymId, cancellationToken);
        return Result.Failure(PlanErrors.FeatureNotAvailable("payment_recording", currentPlan, "Starter"));
    }

    private static PaymentPurpose? ReadPurpose(string text) =>
        Enum.TryParse<PaymentPurpose>(text, true, out var purpose) && Enum.IsDefined(purpose) ? purpose : null;

    /// <summary>The same payment sent again because its answer never reached the desk.</summary>
    private async Task<Guid?> AlreadyRecordedAsync(RecordPaymentCommand request, CancellationToken cancellationToken) =>
        request.PaymentId is { } id && await _book.HasPaymentAsync(MemberOf(request), id, cancellationToken) ? id : null;

    private async Task<Result<Guid>> RecordAsync(
        RecordPaymentCommand request, PaymentMethod method, PaymentPurpose purpose, CancellationToken cancellationToken)
    {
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

    /// <summary>The older page writes the money of a package here: the same money, so the same rules as at the package itself.</summary>
    private async Task<Result<Guid>> RecordForPackageAsync(
        RecordPaymentCommand request, Guid packageId, CancellationToken cancellationToken)
    {
        var account = await _till.OpenAsync(request.GymId, packageId, cancellationToken);
        if (account is null || account.Package.MemberId != request.MemberId)
            return Result.Failure<Guid>(BillingErrors.PackageNotFound);

        var money = new MoneyReceived(request.PaymentId ?? Guid.NewGuid(), request.Amount, request.PaymentMethod);
        var taken = await _till.TakeAsync(account, new MoneyEntry(money, request.RecordedBy), cancellationToken);
        if (taken.IsSuccess)
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        return taken;
    }

    /// <summary>
    /// The desk charges a member for sessions with a coach in one step: the package is created with
    /// its payment, under the same rules as any other sale (one coach at a time, and the same sale
    /// repeated after a timeout is the first one again).
    /// </summary>
    private async Task<Result<Guid>> SellSessionsAsync(
        RecordPaymentCommand request, CancellationToken cancellationToken)
    {
        var asked = new PackageParticipants(request.GymId, request.MemberId, request.TrainerId!.Value);
        var people = await _rules.CheckPeopleAsync(asked, cancellationToken);
        if (people.IsFailure)
            return Result.Failure<Guid>(people.Error);

        var money = new SaleMoney(request.PaymentMethod, request.PaymentId);
        var terms = SaleTerms.OfAnySize(request.SessionCount!.Value, request.Amount);
        var (newId, alreadySold) = await _rules.LookUpAsync(new PackageSale(asked, terms), cancellationToken);
        if (alreadySold is null && await _rules.HasOtherCoachAsync(asked, cancellationToken))
            return Result.Failure<Guid>(BillingErrors.CoachAlreadyAssigned);

        var paid = alreadySold is null
            ? await _book.SellAsync(NewPackage(request, newId), money, cancellationToken)
            : await _book.TakeMoneyOfRepeatAsync(alreadySold, money, cancellationToken);
        if (paid.IsFailure)
            return Result.Failure<Guid>(paid.Error);

        if (paid.Value.IsNew)
            await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(paid.Value.PaymentId);
    }

    // PricePerSession comes from Amount/SessionCount so trainer earnings + remaining sessions
    // are correct downstream.
    private static SessionPackage NewPackage(RecordPaymentCommand request, Guid id)
    {
        var sessionCount = request.SessionCount!.Value;
        return SessionPackage.Create(new SessionPackageDetails
        {
            Id = id,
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

    private static Guid? PackagePaidFor(RecordPaymentCommand request, PaymentPurpose purpose) =>
        purpose == PaymentPurpose.SessionPackage ? request.ReferenceId : null;

    private static PackageOwner MemberOf(RecordPaymentCommand request) => new(request.GymId, request.MemberId);

    /// <summary>A payment for sessions that names no package but a coach and a number of sessions.</summary>
    private static bool IsForNewSessions(RecordPaymentCommand request, PaymentPurpose purpose) =>
        purpose == PaymentPurpose.SessionPackage
        && !request.ReferenceId.HasValue
        && request.TrainerId.HasValue
        && request.SessionCount is > 0;
}
