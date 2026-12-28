using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;
using Microsoft.Extensions.Logging.Abstractions;
using static GymApp.Tests.Application.Billing.BillingSamples;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// A gym moving to Gym 360 brings its old records in one Excel file (founder decision Q35): the
/// packages arrive with the sessions really left, the payments with the day they were really paid.
/// </summary>
public class DataImportBillingHandlerTests
{
    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly IPaymentRepository _payments = Substitute.For<IPaymentRepository>();
    private readonly IGymMemberLookup _people = Substitute.For<IGymMemberLookup>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();

    public DataImportBillingHandlerTests()
    {
        _people.GetUserIdByMemberNumberAsync(Gym, "M-7", Arg.Any<CancellationToken>()).Returns(Member);
        _people.GetUserIdByMemberNumberAsync(Gym, "T-1", Arg.Any<CancellationToken>()).Returns(Coach);
    }

    private static DataImportSessionPackageIntegrationEvent PackageRow(int remaining) =>
        new(Guid.NewGuid(), 2, Gym, "M-7", "T-1", "12 Sessions", 12, remaining, 2000m, "EGP",
            new DateTime(2026, 10, 1), ExpiresAt: null);

    private static DataImportPaymentIntegrationEvent PaymentRow() =>
        new(Guid.NewGuid(), 2, Gym, "M-7", 2000m, "EGP", "Cash", "SessionPackage", "OLD-55", new DateTime(2025, 3, 9));

    private async Task<SessionPackage?> ImportAsync(DataImportSessionPackageIntegrationEvent row)
    {
        SessionPackage? saved = null;
        await _packages.AddAsync(Arg.Do<SessionPackage>(p => saved = p), Arg.Any<CancellationToken>());
        await new DataImportSessionPackageIntegrationEventHandler(
                _packages, _people, _unitOfWork, NullLogger<DataImportSessionPackageIntegrationEventHandler>.Instance)
            .Handle(row, CancellationToken.None);
        return saved;
    }

    private async Task<Payment?> ImportAsync(DataImportPaymentIntegrationEvent row)
    {
        Payment? saved = null;
        await _payments.AddAsync(Arg.Do<Payment>(p => saved = p), Arg.Any<CancellationToken>());
        await new DataImportPaymentIntegrationEventHandler(
                _payments, _people, _unitOfWork, NullLogger<DataImportPaymentIntegrationEventHandler>.Instance)
            .Handle(row, CancellationToken.None);
        return saved;
    }

    // The RemainingSessions column was read and then dropped: a member with 3 sessions left of 12
    // got all 12 back, and a package already finished came back full.
    [Theory]
    [InlineData(12, PackageStatus.Active)]
    [InlineData(3, PackageStatus.Active)]
    [InlineData(0, PackageStatus.Exhausted)]
    public async Task An_imported_package_keeps_the_sessions_that_were_left(int remaining, PackageStatus status)
    {
        var package = await ImportAsync(PackageRow(remaining));

        package!.TotalSessions.Should().Be(12);
        package.RemainingSessions.Should().Be(remaining);
        package.UsedSessions.Should().Be(12 - remaining);
        package.Status.Should().Be(status);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task An_imported_package_belongs_to_the_member_and_coach_in_the_file_at_the_price_paid()
    {
        var package = await ImportAsync(PackageRow(remaining: 5));

        (package!.MemberId, package.TrainerId).Should().Be((Member, Coach));
        package.TotalPrice.Amount.Should().Be(2000m);
        package.PricePerSession.Amount.Should().Be(166.67m);
        package.TemplateId.Should().Be(DataImportSessionPackageIntegrationEventHandler.ImportedPackageTemplateId);
    }

    [Fact]
    public async Task A_package_whose_member_or_coach_is_not_known_is_skipped()
    {
        (await ImportAsync(PackageRow(5) with { MemberNumber = "M-unknown" })).Should().BeNull();
        (await ImportAsync(PackageRow(5) with { TrainerMemberNumber = "T-unknown" })).Should().BeNull();
        (await ImportAsync(PackageRow(5) with { TrainerMemberNumber = null })).Should().BeNull();

        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    // The PaidAt column was dropped: every old payment counted as money taken on the import day.
    [Fact]
    public async Task An_imported_payment_keeps_the_day_it_was_paid()
    {
        var payment = await ImportAsync(PaymentRow());

        payment!.PaidAt.Should().Be(new DateTime(2025, 3, 9));
        payment.Amount.Amount.Should().Be(2000m);
        payment.MemberId.Should().Be(Member);
        payment.ReceiptNumber.Should().Be("OLD-55");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("Card", PaymentMethod.Card)]
    [InlineData("card", PaymentMethod.Card)]
    [InlineData("فيزا", PaymentMethod.Card)]
    [InlineData("Visa", PaymentMethod.Card)]
    [InlineData("Bank Transfer", PaymentMethod.BankTransfer)] // it was kept as cash
    [InlineData("تحويل بنكي", PaymentMethod.BankTransfer)]
    [InlineData("InstaPay", PaymentMethod.BankTransfer)]
    [InlineData("transfer", PaymentMethod.BankTransfer)]
    [InlineData("تحويل على انستا باي", PaymentMethod.BankTransfer)]
    [InlineData("credit card", PaymentMethod.Card)]
    [InlineData("Debit Card", PaymentMethod.Card)]
    [InlineData("MasterCard", PaymentMethod.Card)]
    [InlineData("بطاقة", PaymentMethod.Card)]
    [InlineData("بطاقة بنكية", PaymentMethod.Card)]
    [InlineData("كارت", PaymentMethod.Card)]
    [InlineData("كريدت", PaymentMethod.Card)]
    [InlineData("online", PaymentMethod.Online)]
    [InlineData("اونلاين", PaymentMethod.Online)]
    [InlineData("أونلاين", PaymentMethod.Online)]
    [InlineData("كاش", PaymentMethod.Cash)]
    [InlineData("نقدي", PaymentMethod.Cash)]
    public async Task An_imported_payment_keeps_the_way_it_was_paid(string inFile, PaymentMethod saved) =>
        (await ImportAsync(PaymentRow() with { PaymentMethod = inFile }))!.PaymentMethod.Should().Be(saved);

    // Money on a phone wallet is not in the drawer, though its name says "cash".
    [Theory]
    [InlineData("wallet")]
    [InlineData("محفظة")]
    [InlineData("محفظة إلكترونية")]
    [InlineData("Vodafone Cash")]
    [InlineData("فودافون كاش")]
    [InlineData("Orange Cash")]
    [InlineData("اتصالات كاش")]
    public async Task Money_paid_from_a_phone_wallet_is_not_counted_as_cash(string inFile) =>
        (await ImportAsync(PaymentRow() with { PaymentMethod = inFile }))!.PaymentMethod.Should().Be(PaymentMethod.Online);

    [Theory]
    [InlineData("شيك")]
    [InlineData("99")]
    [InlineData("?")]
    public async Task An_imported_payment_with_a_method_we_do_not_know_counts_as_cash(string inFile) =>
        (await ImportAsync(PaymentRow() with { PaymentMethod = inFile }))!.PaymentMethod.Should().Be(PaymentMethod.Cash);

    [Theory]
    [InlineData("product", PaymentPurpose.Product)]
    [InlineData("MembershipRenewal", PaymentPurpose.Membership)]
    [InlineData("99", PaymentPurpose.Membership)]
    public async Task An_imported_payment_for_something_we_do_not_know_counts_as_membership(string inFile, PaymentPurpose saved)
    {
        (await ImportAsync(PaymentRow() with { Purpose = inFile }))!.Purpose.Should().Be(saved);
    }

    [Fact]
    public async Task A_payment_of_an_unknown_member_is_skipped()
    {
        (await ImportAsync(PaymentRow() with { MemberNumber = "M-unknown" })).Should().BeNull();
    }
}
