using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Application.Billing;

/// <summary>"Valid for N days" on a PT package: optional, 1 day to 2 years, kept on edits that leave it out, removed only on request.</summary>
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

    private static SessionPackageTemplate TemplateValidFor40Days() =>
        SessionPackageTemplate.Create(new SessionPackageTemplateDetails
        {
            GymId = Guid.NewGuid(),
            Name = "20 Sessions",
            SessionCount = 20,
            PricePerSession = Money.Create(135),
            TotalPrice = Money.Create(2700),
            ValidityDays = 40,
        });

    // An emptied "valid for" field used to arrive as "left out", so the limit could never be removed.
    [Theory]
    [InlineData(null, false, 40)]
    [InlineData(50, false, 50)]
    [InlineData(null, true, null)]
    [InlineData(50, true, null)]
    public async Task Update_keeps_changes_or_removes_the_validity(int? days, bool clear, int? expected)
    {
        var template = TemplateValidFor40Days();
        var templates = Substitute.For<ISessionPackageTemplateRepository>();
        templates.GetByIdAsync(template.Id, Arg.Any<CancellationToken>()).Returns(template);
        var command = new UpdatePackageTemplateCommand(template.Id, template.GymId, null, null, null, null, days)
        {
            ClearValidity = clear,
        };

        var result = await new UpdatePackageTemplateCommandHandler(templates, Substitute.For<IBillingUnitOfWork>())
            .Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        template.ValidityDays.Should().Be(expected);
        template.SessionCount.Should().Be(20, "the other terms are left as they were");
    }

    [Fact]
    public void Template_keeps_and_changes_its_validity()
    {
        var template = TemplateValidFor40Days();
        template.ValidityDays.Should().Be(40);

        template.Update(new PackageTerms("20 Sessions", 20, Money.Create(135), Money.Create(2700), 50));

        template.ValidityDays.Should().Be(50);
    }
}
