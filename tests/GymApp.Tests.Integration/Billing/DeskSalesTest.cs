using System.Text.Json;
using GymApp.Common.Application.FeatureFlags;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Tests.Integration.Abstractions;
using GymApp.Tests.Integration.Pt;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Billing;

/// <summary>A gym with its owner, one member and one coach, whose reception sells the way the staff app and website do.</summary>
public abstract class DeskSalesTest : BaseIntegrationTest
{
    protected Guid Member { get; } = Guid.NewGuid();
    protected Guid Coach { get; } = Guid.NewGuid();
    protected Guid GymId { get; private set; }
    protected HttpClient Desk { get; private set; } = null!;
    protected HttpClient Owner { get; private set; } = null!;

    /// <summary>What the gym has switched on; everything unless a test says otherwise.</summary>
    protected virtual string Preset => FeatureRegistry.BusinessPreset;

    protected DeskSalesTest(IntegrationTestWebAppFactory factory) : base(factory) { }

    public override async Task InitializeAsync()
    {
        GymId = await PtTestGym.RegisterAsync(Factory.Services, Member, Preset);
        Desk = InTheGym(Staff("Receptionist"));
        Owner = InTheGym(CreateGymOwnerClient(gymId: GymId));
    }

    protected HttpClient Staff(string subRole) =>
        CreateAuthenticatedClient(new TestPrincipal("gym_staff") { GymId = GymId, StaffRole = "staff", StaffSubRole = subRole });

    protected HttpClient InTheGym(HttpClient client)
    {
        client.DefaultRequestHeaders.Add("X-Gym-Id", GymId.ToString());
        return client;
    }

    protected async Task<Guid> TwelveSessionsFor2000Async()
    {
        var offer = new { gymId = GymId, name = "12 حصة", sessionCount = 12, pricePerSession = 166.67m, totalPrice = 2000m };
        return (await Owner.CreateAsync("api/v1/billing/package-templates", offer)).GetGuid();
    }

    protected object TemplateSale(Guid templateId, string? paymentMethod = null) =>
        new { gymId = GymId, trainerId = Coach, memberId = Member, templateId, paymentMethod };

    protected object SessionsPayment(Guid coach, decimal amount = 1200m) => new
    {
        gymId = GymId, memberId = Member, amount, paymentMethod = "Cash", purpose = "SessionPackage", trainerId = coach, sessionCount = 8,
    };

    protected Task<HttpResponseMessage> PayAsync(object payment) => Desk.PostAsync("api/v1/billing/payments", payment);

    protected async Task<decimal> IncomeAsync() =>
        (await Owner.ReadAsync("api/v1/billing/revenue")).GetProperty("totalRevenue").GetDecimal();

    protected async Task<List<JsonElement>> PackagesAsync() =>
        (await Desk.ReadAsync($"api/v1/billing/packages?memberId={Member}")).EnumerateArray().ToList();

    /// <summary>The platform switches one feature of this gym on or off.</summary>
    protected async Task SwitchAsync(string feature, bool on)
    {
        using var scope = Factory.Services.CreateScope();
        var admin = scope.ServiceProvider.GetRequiredService<IFeatureFlagAdminService>();
        (await admin.SetOverrideAsync(GymId, new FlagOverrideChange(feature, on, "test"), new AdminActor(Guid.NewGuid(), "test")))
            .IsSuccess.Should().BeTrue();
    }

    protected Task CoachLeavesAsync() =>
        GymSeed.SaveAsync(Factory.Services, GymTrainerRequest.CreateRejected(GymId, Coach));

    /// <summary>What happens to a sold package outside the desk, like a session that was trained.</summary>
    protected async Task EditPackageAsync(Guid packageId, Action<SessionPackage> happens)
    {
        using var scope = Factory.Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<BillingDbContext>();
        var package = await db.SessionPackages.Include(p => p.UsageHistory).SingleAsync(p => p.Id == packageId);
        happens(package);
        await db.SaveChangesAsync();
    }
}
