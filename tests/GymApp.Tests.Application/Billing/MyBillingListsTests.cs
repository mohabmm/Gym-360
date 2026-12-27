using GymApp.Modules.Billing.Application.Queries.Payments;
using GymApp.Modules.Billing.Application.Queries.SessionPackages;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;
using static GymApp.Tests.Application.Billing.BillingSamples;

namespace GymApp.Tests.Application.Billing;

/// <summary>What a member sees under "my packages" and "my payments": which rows, and in which order.</summary>
public class MyBillingListsTests
{
    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly IPaymentRepository _payments = Substitute.For<IPaymentRepository>();
    private readonly IGymMembershipChecker _membership = Substitute.For<IGymMembershipChecker>();

    public MyBillingListsTests() =>
        _membership.IsActiveMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(true);

    private async Task<List<string>> PackageNamesAsync(string status, params SessionPackage[] stored)
    {
        _packages.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(stored);
        var result = await new GetMyPackagesQueryHandler(_packages, _membership, Substitute.For<IUserDisplayLookup>())
            .Handle(new GetMyPackagesQuery(Member, Gym, status, 1, 20), CancellationToken.None);
        return result.Value.Items.Select(p => p.Name).ToList();
    }

    private static SessionPackage Named(string name, DateTime? expiresAt = null) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Gym,
            TrainerId = Coach,
            MemberId = Member,
            TemplateId = Guid.Empty,
            Name = name,
            TotalSessions = 2,
            PricePerSession = Money.Create(200m),
            TotalPrice = Money.Create(400m),
            AssignedBy = Guid.NewGuid(),
            ExpiresAt = expiresAt,
        });

    // The package to use first is on top: running ones before finished ones, and the one that
    // expires soonest first; packages that never expire come after those that do.
    [Fact]
    public async Task Running_packages_come_first_and_the_one_expiring_soonest_is_on_top()
    {
        var finished = Named("finished", DateTime.UtcNow.AddDays(1)).UsedUp();
        var noLimit = Named("no limit");
        var soon = Named("soon", DateTime.UtcNow.AddDays(5));
        var later = Named("later", DateTime.UtcNow.AddDays(50));

        (await PackageNamesAsync("All", finished, noLimit, later, soon))
            .Should().Equal("soon", "later", "no limit", "finished");
    }

    [Fact]
    public async Task Of_two_packages_without_expiry_the_newest_is_on_top()
    {
        var older = Named("older");
        await Task.Delay(20);
        var newer = Named("newer");

        (await PackageNamesAsync("All", older, newer)).Should().Equal("newer", "older");
    }

    [Fact]
    public async Task The_status_filter_shows_only_that_status()
    {
        var expired = Named("expired");
        expired.Expire();
        var all = new[] { Named("running"), Named("finished").UsedUp(), expired };

        (await PackageNamesAsync("Active", all)).Should().Equal("running");
        (await PackageNamesAsync("Exhausted", all)).Should().Equal("finished");
        (await PackageNamesAsync("Expired", all)).Should().Equal("expired");
        (await PackageNamesAsync("something else", all)).Should().Equal("running");
    }

    private static Payment PaidOn(int day, PaymentPurpose purpose) => Payment.Create(new PaymentDetails
    {
        GymId = Gym,
        MemberId = Member,
        Amount = Money.Create(500m),
        PaymentMethod = PaymentMethod.Cash,
        Purpose = purpose,
        ReceiptNumber = $"R{day}",
        RecordedBy = Guid.NewGuid(),
        PaidAt = new DateTime(2026, 12, day, 18, 30, 0),
    });

    private async Task<List<string>> ReceiptsAsync(GetMyPaymentsQuery query)
    {
        _payments.GetByMemberAsync(Gym, Member, Arg.Any<CancellationToken>()).Returns(new[]
        {
            PaidOn(3, PaymentPurpose.Membership), PaidOn(20, PaymentPurpose.SessionPackage),
            PaidOn(11, PaymentPurpose.Membership), PaidOn(28, PaymentPurpose.Product),
        });
        var result = await new GetMyPaymentsQueryHandler(_payments, _membership).Handle(query, CancellationToken.None);
        return result.Value.Items.Select(p => p.ReceiptNumber).ToList();
    }

    private static GetMyPaymentsQuery Everything => new(Member, Gym, null, null, "All", 1, 20);

    [Fact]
    public async Task Payments_are_newest_first_and_can_be_narrowed_to_one_purpose()
    {
        foreach (var everything in new[] { "All", "", "nonsense" })
            (await ReceiptsAsync(Everything with { Purpose = everything })).Should().Equal("R28", "R20", "R11", "R3");

        (await ReceiptsAsync(Everything with { Purpose = "Membership" })).Should().Equal("R11", "R3");
        (await ReceiptsAsync(Everything with { Purpose = "sessionpackage" })).Should().Equal("R20");
    }

    [Fact]
    public async Task A_date_range_includes_both_its_first_and_its_last_day()
    {
        var range = Everything with { From = new DateOnly(2026, 12, 11), To = new DateOnly(2026, 12, 20) };

        (await ReceiptsAsync(range)).Should().Equal("R20", "R11");
    }

    // A page number below 1 shows the first page.
    [Fact]
    public async Task Each_page_continues_where_the_one_before_stopped()
    {
        var threeAPage = Everything with { PageSize = 3 };

        (await ReceiptsAsync(threeAPage with { Page = 1 })).Should().Equal("R28", "R20", "R11");
        (await ReceiptsAsync(threeAPage with { Page = 2 })).Should().Equal("R3");
        (await ReceiptsAsync(threeAPage with { Page = 0 })).Should().Equal("R28", "R20", "R11");
    }
}
