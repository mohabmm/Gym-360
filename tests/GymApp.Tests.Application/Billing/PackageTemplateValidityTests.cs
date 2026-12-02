using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Application.Billing;

/// <summary>"Valid for N days" on a PT package: optional, 1 day to 2 years, kept on edits that leave it out.</summary>
public class PackageTemplateValidityTests
{
    private static CreatePackageTemplateCommand Create(int? days) => new(Guid.NewGuid(), "10 Sessions", 10, 180m, days);

    [Theory]
    [InlineData(null)]
    [InlineData(1)]
    [InlineData(20)]
    [InlineData(730)]
    public void Create_accepts_no_validity_or_one_day_to_two_years(int? days) =>
        new CreatePackageTemplateCommandValidator().Validate(Create(days)).IsValid.Should().BeTrue();

    [Theory]
    [InlineData(0)]
    [InlineData(-5)]
    [InlineData(731)]
    public void Create_rejects_a_validity_outside_one_day_to_two_years(int days) =>
        new CreatePackageTemplateCommandValidator().Validate(Create(days)).IsValid.Should().BeFalse();

    [Theory]
    [InlineData(0, false)]
    [InlineData(40, true)]
    [InlineData(731, false)]
    public void Update_checks_the_validity_only_when_given(int days, bool valid) =>
        new UpdatePackageTemplateCommandValidator()
            .Validate(new UpdatePackageTemplateCommand(Guid.NewGuid(), Guid.NewGuid(), null, null, null, null, days))
            .IsValid.Should().Be(valid);

    [Fact]
    public void Template_keeps_and_changes_its_validity()
    {
        var template = SessionPackageTemplate.Create(new SessionPackageTemplateDetails
        {
            GymId = Guid.NewGuid(),
            Name = "20 Sessions",
            SessionCount = 20,
            PricePerSession = Money.Create(135),
            TotalPrice = Money.Create(2700),
            ValidityDays = 40,
        });
        template.ValidityDays.Should().Be(40);

        template.Update(new PackageTerms("20 Sessions", 20, Money.Create(135), Money.Create(2700), 50));

        template.ValidityDays.Should().Be(50);
    }
}
