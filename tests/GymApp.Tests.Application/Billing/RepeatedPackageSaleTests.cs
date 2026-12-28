using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.Commands.SessionPackages;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.IntegrationEvents;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// Reception sells 8 sessions for 4,000 EGP cash, the server saves it, the phone times out, the
/// app offers the sale again and reception repeats it. That used to create a second package and a
/// second payment once same-coach renewals were allowed. The repeat now answers with the first.
/// </summary>
public class RepeatedPackageSaleTests
{
    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly IPaymentRepository _payments = Substitute.For<IPaymentRepository>();
    private readonly ISessionPackageTemplateRepository _templates = Substitute.For<ISessionPackageTemplateRepository>();
    private readonly IFeatureFlagService _flags = Substitute.For<IFeatureFlagService>();
    private readonly IBillingUnitOfWork _uow = Substitute.For<IBillingUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly SoldPackages _sold;
    private readonly QuickAssignSessionPackageCommandHandler _quickAssign;
    private readonly AssignSessionPackageCommandHandler _templateAssign;

    private static readonly Guid GymId = Guid.NewGuid();
    private static readonly Guid MemberId = Guid.NewGuid();
    private static readonly Guid CoachId = Guid.NewGuid();
    private static readonly Guid StaffId = Guid.NewGuid();

    private readonly SessionPackageTemplate _twelve = Template("12 sessions", 12);
    private readonly SessionPackageTemplate _twentyFour = Template("24 sessions", 24);

    public RepeatedPackageSaleTests()
    {
        _flags.IsEnabledAsync(GymId, Arg.Any<string>(), Arg.Any<CancellationToken>())
            .Returns(ci => ci.ArgAt<string>(1) != FeatureKeys.PtAutoExpiry);
        _templates.GetByIdAsync(_twelve.Id, Arg.Any<CancellationToken>()).Returns(_twelve);
        _templates.GetByIdAsync(_twentyFour.Id, Arg.Any<CancellationToken>()).Returns(_twentyFour);
        _sold = new SoldPackages(_packages, _payments);
        var desk = new SaleDesk(_packages, _payments, _events);
        _quickAssign = new QuickAssignSessionPackageCommandHandler(desk.Rules, desk.Book, _flags, _uow);
        _templateAssign = new AssignSessionPackageCommandHandler(desk.Rules, desk.Book, _templates, _flags, _uow);
    }

    private static SessionPackageTemplate Template(string name, int sessions) =>
        SessionPackageTemplate.Create(new SessionPackageTemplateDetails
        {
            GymId = GymId,
            Name = name,
            SessionCount = sessions,
            PricePerSession = Money.Create(150),
            TotalPrice = Money.Create(150 * sessions),
        });

    private static QuickAssignSessionPackageCommand EightForFourThousandCash =>
        new(GymId, CoachId, MemberId, 8, StaffId, TotalPrice: 4000m, PaymentMethod: "Cash");

    private Task<Result<Guid>> Sell(QuickAssignSessionPackageCommand sale) =>
        _quickAssign.Handle(sale, CancellationToken.None);

    private Task<Result<Guid>> Sell(SessionPackageTemplate template) =>
        _templateAssign.Handle(
            new AssignSessionPackageCommand(GymId, CoachId, MemberId, template.Id, StaffId, ExpiresAt: null),
            CancellationToken.None);

    private Task<Result<Guid>> SellTheUsual(bool fromTemplate) =>
        fromTemplate ? Sell(_twelve) : Sell(EightForFourThousandCash);

    private async Task PaymentsRecordedShouldBe(int count) =>
        await _payments.ReceivedWithAnyArgs(count).AddAsync(default!, default);

    private void MemberToldOfPayment(int times) =>
        _events.Received(times).Enqueue(Arg.Is<PaymentReceivedIntegrationEvent>(e => e.MemberId == MemberId && e.Amount == 4000m));

    [Fact]
    public async Task The_same_quick_sale_twice_makes_one_package_and_one_payment()
    {
        var first = await Sell(EightForFourThousandCash);
        var repeat = await Sell(EightForFourThousandCash);

        repeat.IsSuccess.Should().BeTrue();
        repeat.Value.Should().Be(first.Value);
        _sold.All.Should().ContainSingle();
        await PaymentsRecordedShouldBe(1);
        MemberToldOfPayment(times: 1);
        await _uow.ReceivedWithAnyArgs(1).SaveChangesAsync(default);
    }

    [Theory]
    [InlineData(10, 4000)]
    [InlineData(8, 4500)]
    public async Task A_different_size_or_price_right_after_is_a_new_sale(int sessions, int price)
    {
        await Sell(EightForFourThousandCash);

        var other = await Sell(EightForFourThousandCash with { SessionCount = sessions, TotalPrice = price });

        other.IsSuccess.Should().BeTrue();
        _sold.All.Should().HaveCount(2);
        await PaymentsRecordedShouldBe(2);
    }

    [Fact]
    public async Task The_same_template_sale_twice_makes_one_package()
    {
        var first = await Sell(_twelve);
        var repeat = await Sell(_twelve);

        repeat.IsSuccess.Should().BeTrue();
        repeat.Value.Should().Be(first.Value);
        _sold.All.Should().ContainSingle();
    }

    [Fact]
    public async Task Another_template_right_after_is_a_new_sale()
    {
        await Sell(_twelve);

        var other = await Sell(_twentyFour);

        other.IsSuccess.Should().BeTrue();
        _sold.All.Should().HaveCount(2);
    }

    [Theory]
    [InlineData(false, 9, 1)]
    [InlineData(false, 11, 2)]
    [InlineData(true, 9, 1)]
    [InlineData(true, 11, 2)]
    public async Task The_same_sale_is_a_new_one_again_after_ten_minutes(bool fromTemplate, int minutesLater, int packages)
    {
        await SellTheUsual(fromTemplate);
        _sold.Age = TimeSpan.FromMinutes(minutesLater);

        var later = await SellTheUsual(fromTemplate);

        later.IsSuccess.Should().BeTrue();
        _sold.All.Should().HaveCount(packages);
        await PaymentsRecordedShouldBe(fromTemplate ? 0 : packages);
    }

    [Fact]
    public async Task A_repeated_free_trial_answers_with_the_trial_already_saved()
    {
        var trial = new QuickAssignSessionPackageCommand(GymId, CoachId, MemberId, 2, StaffId, IsTrial: true);

        var first = await Sell(trial);
        var repeat = await Sell(trial);

        repeat.IsSuccess.Should().BeTrue();
        repeat.Value.Should().Be(first.Value);
        _sold.All.Should().ContainSingle();
        MemberToldOfPayment(times: 0);
    }

    [Fact]
    public async Task A_package_already_used_up_is_never_taken_for_the_repeat()
    {
        var single = EightForFourThousandCash with { SessionCount = 1, TotalPrice = 500m };
        await Sell(single);
        _sold.All[0].UseSession(Guid.NewGuid());

        var next = await Sell(single);

        next.IsSuccess.Should().BeTrue();
        _sold.All.Should().HaveCount(2);
        await PaymentsRecordedShouldBe(2);
    }
}
