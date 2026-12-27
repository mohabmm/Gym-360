using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// The desk edits a package on the price list: what it changed is saved, what it left alone stays.
/// The sample is "12 sessions for 2000": 166.67 a session, which times 12 is 2000.04, not 2000.
/// </summary>
public class UpdatePackageTemplateCommandHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();

    private readonly ISessionPackageTemplateRepository _templates = Substitute.For<ISessionPackageTemplateRepository>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();
    private readonly SessionPackageTemplate _template = SessionPackageTemplate.Create(new SessionPackageTemplateDetails
    {
        GymId = Gym,
        Name = "12 Sessions",
        SessionCount = 12,
        PricePerSession = Money.Create(166.67m),
        TotalPrice = Money.Create(2000m),
    });

    public UpdatePackageTemplateCommandHandlerTests() =>
        _templates.GetByIdAsync(_template.Id, Arg.Any<CancellationToken>()).Returns(_template);

    private UpdatePackageTemplateCommand NoChange() => new(_template.Id, Gym, null, null, null, null);

    private async Task<string> EditAsync(UpdatePackageTemplateCommand command)
    {
        var result = await new UpdatePackageTemplateCommandHandler(_templates, _unitOfWork)
            .Handle(command, CancellationToken.None);
        return result.IsSuccess ? "saved" : result.Error.Code;
    }

    private void PriceShouldBe(decimal perSession, decimal total)
    {
        _template.PricePerSession.Amount.Should().Be(perSession);
        _template.TotalPrice.Amount.Should().Be(total);
    }

    private async Task ShouldBeSavedAsync()
    {
        _templates.Received(1).Update(_template);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // The staff app's switch sends only "isActive". The total was then worked out again from the
    // rounded per-session price, so hiding and showing the 2000 package made it 2000.04.
    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Hiding_or_showing_a_package_is_saved_and_keeps_its_price(bool shown)
    {
        if (shown) _template.Deactivate();

        await EditAsync(NoChange() with { IsActive = shown });

        _template.IsActive.Should().Be(shown);
        PriceShouldBe(166.67m, 2000m);
        await ShouldBeSavedAsync();
    }

    // The staff website sends the session count and per-session price back unchanged with a new name.
    [Fact]
    public async Task Renaming_a_package_keeps_its_price()
    {
        await EditAsync(NoChange() with { Name = "Summer 12", SessionCount = 12, PricePerSession = 166.67m });

        _template.Name.Should().Be("Summer 12");
        PriceShouldBe(166.67m, 2000m);
    }

    [Fact]
    public async Task An_edit_that_leaves_the_name_and_visibility_out_keeps_them()
    {
        _template.Deactivate();

        await EditAsync(NoChange() with { ValidityDays = 60 });

        _template.Name.Should().Be("12 Sessions");
        _template.IsActive.Should().BeFalse();
        await ShouldBeSavedAsync();
    }

    [Fact]
    public async Task A_new_total_price_is_kept_exactly_as_typed()
    {
        await EditAsync(NoChange() with { TotalPrice = 1700m });

        PriceShouldBe(141.67m, 1700m);
    }

    [Theory]
    [InlineData(null, 200, 2400)]
    [InlineData(10, 200, 2000)]
    public async Task A_new_session_price_or_size_reprices_the_whole_package(int? sessions, int perSession, int total)
    {
        await EditAsync(NoChange() with { SessionCount = sessions, PricePerSession = perSession });

        _template.SessionCount.Should().Be(sessions ?? 12);
        PriceShouldBe(perSession, total);
    }

    [Fact]
    public async Task Another_gyms_package_or_an_unknown_one_is_not_found_and_nothing_is_saved()
    {
        const string notFound = "Billing.PackageTemplateNotFound";

        (await EditAsync(NoChange() with { GymId = Guid.NewGuid(), Name = "Hacked" })).Should().Be(notFound);
        (await EditAsync(NoChange() with { TemplateId = Guid.NewGuid() })).Should().Be(notFound);

        _template.Name.Should().Be("12 Sessions");
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }
}
