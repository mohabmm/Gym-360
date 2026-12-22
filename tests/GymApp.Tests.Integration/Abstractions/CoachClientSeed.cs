using GymApp.Modules.Billing.Application.Abstractions;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Abstractions;

/// <summary>
/// Makes a member a coach's client the way the product does: a session package with that coach
/// at the gym. <c>finished</c> leaves the package expired (the coach app's "Finished packages").
/// </summary>
internal static class CoachClientSeed
{
    internal sealed record CoachClient(Guid GymId, Guid TrainerId, Guid MemberId);

    public static async Task AssignPackageAsync(IServiceProvider services, CoachClient pair, bool finished = false)
    {
        var package = SessionPackage.Create(new SessionPackageDetails
        {
            GymId = pair.GymId,
            TrainerId = pair.TrainerId,
            MemberId = pair.MemberId,
            TemplateId = Guid.NewGuid(),
            Name = "10 Sessions",
            TotalSessions = 10,
            PricePerSession = Money.Create(500m),
            TotalPrice = Money.Create(5000m),
            AssignedBy = Guid.NewGuid(),
            ExpiresAt = DateTime.UtcNow.AddMonths(3)
        });
        if (finished)
            package.Expire();

        await services.GetRequiredService<ISessionPackageRepository>().AddAsync(package);
        await services.GetRequiredService<IBillingUnitOfWork>().SaveChangesAsync();
    }
}
