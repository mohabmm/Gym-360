using GymApp.Common.Application.Tenancy;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.ValueObjects;
using GymApp.Modules.Billing.Infrastructure.Data;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.HardTenancy;

/// <summary>Ready-made payments and packages for a gym that has its own tables.</summary>
internal static class BillingRecords
{
    public static Payment Payment(GymRegistration gym, decimal amount, DateTime? paidAt = null) =>
        Modules.Billing.Domain.Entities.Payment.Create(new PaymentDetails
        {
            GymId = gym.GymId,
            MemberId = Guid.NewGuid(),
            Amount = Money.Create(amount),
            PaymentMethod = PaymentMethod.Cash,
            Purpose = PaymentPurpose.Membership,
            ReceiptNumber = $"RCP-{Guid.NewGuid():N}"[..20],
            RecordedBy = Guid.NewGuid(),
            PaidAt = paidAt,
        });

    public static SessionPackage Package(GymRegistration gym, DateTime? expiresAt = null, int sessions = 10) =>
        SessionPackage.Create(new SessionPackageDetails
        {
            GymId = gym.GymId,
            TrainerId = Guid.NewGuid(),
            MemberId = Guid.NewGuid(),
            TemplateId = Guid.NewGuid(),
            Name = $"{sessions} Sessions",
            TotalSessions = sessions,
            PricePerSession = Money.Create(500m),
            TotalPrice = Money.Create(500m * sessions),
            AssignedBy = Guid.NewGuid(),
            ExpiresAt = expiresAt,
        });

    public static async Task SaveAsync(this HardTenancyWebAppFactory factory, GymRegistration gym, params object[] records)
    {
        using var scope = factory.ScopeFor(gym);
        var billing = scope.ServiceProvider.GetRequiredService<BillingDbContext>();
        billing.AddRange(records);
        await billing.SaveChangesAsync();
    }

    public static async Task<SessionPackage> LoadPackageAsync(this HardTenancyWebAppFactory factory, GymRegistration gym, Guid id)
    {
        using var scope = factory.ScopeFor(gym);
        return (await scope.ServiceProvider.GetRequiredService<BillingDbContext>().SessionPackages.FindAsync(id))!;
    }
}
