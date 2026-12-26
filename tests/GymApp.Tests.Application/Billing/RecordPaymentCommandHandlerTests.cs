using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.IntegrationEvents;
using GymApp.Modules.Billing.Shared;
using GymApp.Common.Application.Errors;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Commands.Payments;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Application.Abstractions;

namespace GymApp.Tests.Application.Billing;

public class RecordPaymentCommandHandlerTests
{
    private readonly IPaymentRepository _paymentRepository = Substitute.For<IPaymentRepository>();
    private readonly ISessionPackageRepository _sessionPackageRepository = Substitute.For<ISessionPackageRepository>();
    private readonly IGymPlanService _gymPlanService = Substitute.For<IGymPlanService>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly RecordPaymentCommandHandler _sut;

    public RecordPaymentCommandHandlerTests()
    {
        _sut = new RecordPaymentCommandHandler(_paymentRepository, _sessionPackageRepository, _gymPlanService, _unitOfWork, _events);
    }

    private static RecordPaymentCommand CreateValidCommand(Guid? gymId = null) =>
        new(
            GymId: gymId ?? Guid.NewGuid(),
            MemberId: Guid.NewGuid(),
            Amount: 500m,
            PaymentMethod: "Cash",
            Purpose: "Membership",
            ReferenceId: null,
            RecordedBy: Guid.NewGuid());

    private async Task<Payment?> RecordAsync(RecordPaymentCommand command)
    {
        Payment? saved = null;
        await _paymentRepository.AddAsync(Arg.Do<Payment>(p => saved = p), Arg.Any<CancellationToken>());
        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "payment_recording", Arg.Any<CancellationToken>()).Returns(true);
        await _sut.Handle(command, CancellationToken.None);
        return saved;
    }

    private async Task NoPackageShouldBeCreatedAsync() =>
        await _sessionPackageRepository.DidNotReceiveWithAnyArgs().AddAsync(default!, default);

    // The desk charges a member for sessions with a coach in one step: the money and the
    // sessions must be saved together and point at each other.
    [Fact]
    public async Task Charging_for_sessions_with_a_coach_creates_the_package_the_payment_pays_for()
    {
        SessionPackage? package = null;
        await _sessionPackageRepository.AddAsync(Arg.Do<SessionPackage>(p => package = p), Arg.Any<CancellationToken>());
        var command = CreateValidCommand() with { Amount = 2400m, Purpose = "SessionPackage", TrainerId = Guid.NewGuid(), SessionCount = 12 };

        var payment = await RecordAsync(command);

        package!.TrainerId.Should().Be(command.TrainerId!.Value);
        package.MemberId.Should().Be(command.MemberId);
        package.RemainingSessions.Should().Be(12);
        package.PricePerSession.Amount.Should().Be(200m);
        package.TotalPrice.Amount.Should().Be(2400m);
        payment!.ReferenceId.Should().Be(package.Id);
        payment.Purpose.Should().Be(PaymentPurpose.SessionPackage);
        _events.Received(1).Enqueue(Arg.Is<SessionPackageAssignedIntegrationEvent>(e =>
            e.TrainerId == package.TrainerId && e.MemberId == command.MemberId));
    }

    [Fact]
    public async Task Paying_for_a_package_the_member_already_has_does_not_create_a_second_one()
    {
        var existing = Guid.NewGuid();
        var command = CreateValidCommand() with
        {
            Purpose = "SessionPackage", ReferenceId = existing, TrainerId = Guid.NewGuid(), SessionCount = 12,
        };

        (await RecordAsync(command))!.ReferenceId.Should().Be(existing);

        await NoPackageShouldBeCreatedAsync();
    }

    [Fact]
    public async Task A_membership_payment_never_creates_a_session_package()
    {
        var command = CreateValidCommand() with { TrainerId = Guid.NewGuid(), SessionCount = 12 };

        (await RecordAsync(command))!.ReferenceId.Should().BeNull();

        await NoPackageShouldBeCreatedAsync();
    }

    // The website and the apps spell these in different letter case.
    [Theory]
    [InlineData("cash", "membership", PaymentMethod.Cash, PaymentPurpose.Membership)]
    [InlineData("banktransfer", "product", PaymentMethod.BankTransfer, PaymentPurpose.Product)]
    public async Task Method_and_purpose_are_read_in_any_letter_case(
        string typedMethod, string typedPurpose, PaymentMethod method, PaymentPurpose purpose)
    {
        var payment = await RecordAsync(CreateValidCommand() with { PaymentMethod = typedMethod, Purpose = typedPurpose });

        (payment!.PaymentMethod, payment.Purpose).Should().Be((method, purpose));
    }

    [Fact]
    public async Task Handle_FeatureEnabled_RecordsPayment()
    {
        // Arrange
        var command = CreateValidCommand();
        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "payment_recording", Arg.Any<CancellationToken>())
            .Returns(true);
        _gymPlanService.GetPlanCodeAsync(command.GymId, Arg.Any<CancellationToken>())
            .Returns("starter");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        result.Value.Should().NotBeEmpty();
        await _paymentRepository.Received(1).AddAsync(
            Arg.Is<Payment>(p => p.GymId == command.GymId && p.MemberId == command.MemberId
                && p.RecordedBy == command.RecordedBy && p.Amount.Amount == 500m),
            Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_FeatureDisabled_ReturnsFeatureNotAvailable()
    {
        // Arrange
        var command = CreateValidCommand();
        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "payment_recording", Arg.Any<CancellationToken>())
            .Returns(false);
        _gymPlanService.GetPlanCodeAsync(command.GymId, Arg.Any<CancellationToken>())
            .Returns("free");

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("PLAN.FEATURE_NOT_AVAILABLE");
        await _paymentRepository.DidNotReceive().AddAsync(Arg.Any<Payment>(), Arg.Any<CancellationToken>());
    }

    // "99" is a number, not a method: Enum.TryParse takes any number, so it used to be saved.
    [Theory]
    [InlineData("Bitcoin")]
    [InlineData("99")]
    public async Task Handle_InvalidPaymentMethod_ReturnsFailure(string method)
    {
        // Arrange
        var command = new RecordPaymentCommand(
            GymId: Guid.NewGuid(),
            MemberId: Guid.NewGuid(),
            Amount: 500m,
            PaymentMethod: method,
            Purpose: "Membership",
            ReferenceId: null,
            RecordedBy: Guid.NewGuid());

        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "payment_recording", Arg.Any<CancellationToken>())
            .Returns(true);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("Billing.InvalidPaymentMethod");
        await _paymentRepository.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Theory]
    [InlineData("InvalidPurpose")]
    [InlineData("99")]
    public async Task Handle_InvalidPurpose_ReturnsFailure(string purpose)
    {
        // Arrange
        var command = new RecordPaymentCommand(
            GymId: Guid.NewGuid(),
            MemberId: Guid.NewGuid(),
            Amount: 500m,
            PaymentMethod: "Cash",
            Purpose: purpose,
            ReferenceId: null,
            RecordedBy: Guid.NewGuid());

        _gymPlanService.IsFeatureEnabledAsync(command.GymId, "payment_recording", Arg.Any<CancellationToken>())
            .Returns(true);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("Billing.InvalidPurpose");
        await _paymentRepository.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }
}
