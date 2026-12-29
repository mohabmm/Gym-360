using GymApp.Common.Application.Messaging;
using GymApp.Modules.Billing.Application.Commands.SessionPackages;
using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Gyms.Shared;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Billing;

/// <summary>What the sale handlers work with, over substitute tables. Whoever is asked about is in the gym.</summary>
internal sealed record SaleDesk(ISessionPackageRepository Packages, IPaymentRepository Payments, IIntegrationEventPublisher Notices)
{
    /// <summary>Coaches the gym removed; nobody until a test says so.</summary>
    public IRemovedTrainerLookup RemovedCoaches { get; } = Substitute.For<IRemovedTrainerLookup>();

    public PackageSaleRules Rules => new(Packages, WithEveryone(), RemovedCoaches, Substitute.For<IUserProfileLookup>());

    public SaleBook Book => new(Packages, Payments, Notices, new CoachHandover(Packages, RemovedCoaches));

    public PackageTill Till => new(Packages, Payments, Book);

    private static IGymMembershipChecker WithEveryone()
    {
        var gym = Substitute.For<IGymMembershipChecker>();
        gym.IsActiveMemberAsync(default, default, default).ReturnsForAnyArgs(true);
        return gym;
    }
}
