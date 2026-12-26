using FluentValidation.TestHelper;
using GymApp.Modules.Billing.Application.Commands.Payments;

namespace GymApp.Tests.Application.Validators;

public class RecordPaymentCommandValidatorTests
{
    private readonly RecordPaymentCommandValidator _validator = new();

    private static RecordPaymentCommand CreateValidCommand() =>
        new(
            GymId: Guid.NewGuid(),
            MemberId: Guid.NewGuid(),
            Amount: 500m,
            PaymentMethod: "Cash",
            Purpose: "Membership",
            ReferenceId: null,
            RecordedBy: Guid.NewGuid());

    [Fact]
    public void Validate_ValidCommand_PassesValidation()
    {
        var result = _validator.TestValidate(CreateValidCommand());
        result.ShouldNotHaveAnyValidationErrors();
    }

    [Fact]
    public void Validate_EmptyGymId_HasValidationError()
    {
        var command = CreateValidCommand() with { GymId = Guid.Empty };
        var result = _validator.TestValidate(command);
        result.ShouldHaveValidationErrorFor(x => x.GymId);
    }

    [Fact]
    public void Validate_EmptyMemberId_HasValidationError()
    {
        var command = CreateValidCommand() with { MemberId = Guid.Empty };
        var result = _validator.TestValidate(command);
        result.ShouldHaveValidationErrorFor(x => x.MemberId);
    }

    [Fact]
    public void Validate_ZeroAmount_HasValidationError()
    {
        var command = CreateValidCommand() with { Amount = 0 };
        var result = _validator.TestValidate(command);
        result.ShouldHaveValidationErrorFor(x => x.Amount);
    }

    [Fact]
    public void Validate_NegativeAmount_HasValidationError()
    {
        var command = CreateValidCommand() with { Amount = -100m };
        var result = _validator.TestValidate(command);
        result.ShouldHaveValidationErrorFor(x => x.Amount);
    }

    [Fact]
    public void Validate_EmptyPaymentMethod_HasValidationError()
    {
        var command = CreateValidCommand() with { PaymentMethod = "" };
        var result = _validator.TestValidate(command);
        result.ShouldHaveValidationErrorFor(x => x.PaymentMethod);
    }

    [Fact]
    public void Validate_EmptyPurpose_HasValidationError()
    {
        var command = CreateValidCommand() with { Purpose = "" };
        var result = _validator.TestValidate(command);
        result.ShouldHaveValidationErrorFor(x => x.Purpose);
    }

    [Fact]
    public void Validate_EmptyRecordedBy_HasValidationError()
    {
        var command = CreateValidCommand() with { RecordedBy = Guid.Empty };
        var result = _validator.TestValidate(command);
        result.ShouldHaveValidationErrorFor(x => x.RecordedBy);
    }

    private static RecordPaymentCommand SessionsWithACoach(int? sessions) =>
        CreateValidCommand() with { Purpose = "SessionPackage", TrainerId = Guid.NewGuid(), SessionCount = sessions };

    // The desk sells sessions in fours, up to 40, when it charges and assigns the coach in one step.
    [Theory]
    [InlineData(4, true)]
    [InlineData(12, true)]
    [InlineData(40, true)]
    [InlineData(0, false)]
    [InlineData(6, false)]
    [InlineData(44, false)]
    [InlineData(null, false)]
    public void Charging_for_sessions_takes_multiples_of_four_up_to_forty(int? sessions, bool valid) =>
        _validator.Validate(SessionsWithACoach(sessions)).IsValid.Should().Be(valid);

    // "1" is the number behind "SessionPackage": it skipped these checks and took the money
    // without giving the member any sessions.
    [Theory]
    [InlineData("SessionPackage")]
    [InlineData("sessionpackage")]
    [InlineData("1")]
    public void Charging_for_sessions_needs_a_coach(string purpose)
    {
        var result = _validator.TestValidate(SessionsWithACoach(8) with { Purpose = purpose, TrainerId = null });

        result.ShouldHaveValidationErrorFor(x => x.TrainerId);
    }

    [Fact]
    public void Paying_for_an_existing_package_needs_neither_coach_nor_session_count()
    {
        var command = CreateValidCommand() with { Purpose = "SessionPackage", ReferenceId = Guid.NewGuid() };

        _validator.Validate(command).IsValid.Should().BeTrue();
    }
}
