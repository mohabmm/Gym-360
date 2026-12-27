using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Shared;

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

    // The price list never shows a package with no name, no sessions or a price of zero.
    [Fact]
    public void A_new_package_needs_a_gym_a_name_sessions_and_a_price()
    {
        var valid = Create(null) with { TotalPrice = 1800m };
        var validator = new CreatePackageTemplateCommandValidator();

        validator.Validate(valid).IsValid.Should().BeTrue();
        new[]
        {
            valid with { GymId = Guid.Empty },
            valid with { Name = "" },
            valid with { Name = new string('x', 201) },
            valid with { SessionCount = 0 },
            valid with { PricePerSession = 0m },
            valid with { TotalPrice = 0m },
        }.Should().OnlyContain(c => !validator.Validate(c).IsValid);
    }

    [Fact]
    public void An_edit_is_checked_only_for_the_fields_it_sends()
    {
        var edit = new UpdatePackageTemplateCommand(Guid.NewGuid(), Guid.NewGuid(), null, null, null, IsActive: false);
        var validator = new UpdatePackageTemplateCommandValidator();

        validator.Validate(edit).IsValid.Should().BeTrue();
        new[]
        {
            edit with { TemplateId = Guid.Empty },
            edit with { SessionCount = 0 },
            edit with { SessionCount = 1001 },
            edit with { PricePerSession = -1m },
            edit with { TotalPrice = -1m },
            edit with { Name = new string('x', 201) },
        }.Should().OnlyContain(c => !validator.Validate(c).IsValid);
    }

    // The desk types the total it charges; without one the total is sessions times price.
    [Fact]
    public async Task A_new_package_is_saved_with_the_total_the_desk_charges()
    {
        var tenSessionsAt180 = Create(null);

        var untyped = await SavedAsync(tenSessionsAt180 with { TotalPrice = null });
        var typed = await SavedAsync(tenSessionsAt180 with { TotalPrice = 1700m });

        (untyped.PricePerSession.Amount, untyped.TotalPrice.Amount).Should().Be((180m, 1800m));
        (typed.PricePerSession.Amount, typed.TotalPrice.Amount).Should().Be((170m, 1700m));
    }

    private static async Task<SessionPackageTemplate> SavedAsync(CreatePackageTemplateCommand command)
    {
        var templates = Substitute.For<ISessionPackageTemplateRepository>();
        SessionPackageTemplate? saved = null;
        await templates.AddAsync(Arg.Do<SessionPackageTemplate>(t => saved = t), Arg.Any<CancellationToken>());
        var plans = Substitute.For<IGymPlanService>();
        plans.IsFeatureEnabledAsync(Arg.Any<Guid>(), "session_packages", Arg.Any<CancellationToken>()).Returns(true);
        var unitOfWork = Substitute.For<IBillingUnitOfWork>();

        await new CreatePackageTemplateCommandHandler(templates, plans, unitOfWork).Handle(command, CancellationToken.None);

        await unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
        return saved!;
    }
}
