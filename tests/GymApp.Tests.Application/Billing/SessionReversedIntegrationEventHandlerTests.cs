using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// The desk reversed a disputed session: the package gets the session back and the coach is no
/// longer paid for it. Before, the earnings record stayed.
/// </summary>
public class SessionReversedIntegrationEventHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();
    private static readonly Guid SessionId = Guid.NewGuid();

    private readonly ISessionPackageRepository _packages = Substitute.For<ISessionPackageRepository>();
    private readonly ITrainerEarningsRepository _earnings = Substitute.For<ITrainerEarningsRepository>();
    private readonly IBillingUnitOfWork _unitOfWork = Substitute.For<IBillingUnitOfWork>();

    private Task ReverseAsync() =>
        new SessionReversedIntegrationEventHandler(_packages, _earnings, _unitOfWork)
            .Handle(new SessionReversedIntegrationEvent(SessionId, Coach, Member, Gym), CancellationToken.None);

    private SessionPackage PackageThatCountedTheSession()
    {
        var package = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = Gym,
            TrainerId = Coach,
            MemberId = Member,
            TemplateId = Guid.Empty,
            Name = "Custom: 4 sessions",
            TotalSessions = 4,
            PricePerSession = Money.Create(500m),
            TotalPrice = Money.Create(2000m),
            AssignedBy = Guid.NewGuid(),
        });
        package.UseSession(SessionId);
        _packages.FindByUsageSessionAsync(new PackageSessionRef(Gym, SessionId), Arg.Any<CancellationToken>())
            .Returns(package);
        return package;
    }

    [Fact]
    public async Task The_package_gets_the_session_back_and_the_coachs_earnings_for_it_are_removed()
    {
        var package = PackageThatCountedTheSession();

        await ReverseAsync();

        package.RemainingSessions.Should().Be(4);
        _packages.Received(1).Update(package);
        await _earnings.Received(1).RemoveForSessionAsync(new PackageSessionRef(Gym, SessionId), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Earnings_are_removed_even_when_no_package_counted_the_session()
    {
        await ReverseAsync();

        await _earnings.Received(1).RemoveForSessionAsync(new PackageSessionRef(Gym, SessionId), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }
}
