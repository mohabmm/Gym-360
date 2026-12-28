using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Infrastructure.Data;
using GymApp.Modules.Billing.Infrastructure.Seed;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Api.Seed;

/// <summary>
/// Seeds a demo gym end-to-end so the platform is functional out of the box:
/// Gym (approved) → Pro subscription → session policy → Mens/Womens sections →
/// StaffRoles (owner + receptionist) → Identity gym memberships (owner/staff/trainer/trainee).
/// Idempotent: safe to run on every boot.
/// </summary>
public static class DemoGymSeeder
{
    private const string DemoGymCode = "DEMO01";
    private const string OwnerEmail = "owner@demo.local";
    private const string StaffEmail = "staff@demo.local";
    private const string TrainerEmail = "trainer@demo.local";
    private const string TraineeEmail = "trainee@demo.local";

    private static readonly (string Email, StaffRoleType Role)[] StaffSeeds =
    {
        (OwnerEmail, StaffRoleType.Owner),
        (StaffEmail, StaffRoleType.Receptionist),
    };

    private static readonly (string Email, UserRole Role, string? Section)[] MembershipSeeds =
    {
        (OwnerEmail,   UserRole.GymOwner, null),
        (StaffEmail,   UserRole.GymStaff, null),
        (TrainerEmail, UserRole.Trainer,  null),
        (TraineeEmail, UserRole.Trainee,  "Mens"),
    };

    public static async Task SeedAsync(IServiceProvider services, CancellationToken ct = default)
    {
        var sp = services;
        var logger = sp.GetRequiredService<ILoggerFactory>().CreateLogger("DemoGymSeeder");

        var gymsCtx = sp.GetRequiredService<GymsDbContext>();
        var billingCtx = sp.GetRequiredService<BillingDbContext>();

        var ownerAggregateId = await ResolveOwnerAggregateIdAsync(services, logger, ct);
        if (ownerAggregateId is null)
            return;

        var gym = await EnsureGymAsync(gymsCtx, ownerAggregateId.Value, logger, ct);
        if (!await IsDemoGymAsync(sp, gym, ownerAggregateId.Value, ct))
        {
            logger.LogWarning("DemoGymSeeder: gym {GymId} belongs to somebody, not to the demo — skipping", gym.Id);
            return;
        }

        await AlignRegistryOwnerAsync(sp, gym.Id, ownerAggregateId.Value, ct);

        await EnsureGymDefaultsAsync(gymsCtx, gym.Id, ct);
        await EnsureStaffRolesAsync(services, gymsCtx, gym.Id, ct);
        await gymsCtx.SaveChangesAsync(ct);

        await EnsureProSubscriptionAsync(billingCtx, gym.Id, logger, ct);

        var traineeNumbers = await RegisterTraineesAsync(services, gymsCtx, gym, ct);
        await LinkMembershipsAsync(services, gym.Id, traineeNumbers, ct);

        logger.LogInformation("DemoGymSeeder: done ({GymId})", gym.Id);
    }

    /// <summary>
    /// On a server whose first gym is a customer's, every start used to hand that gym, its members and its
    /// money to the demo owner, and its own owner could no longer open it.
    /// </summary>
    private static async Task<bool> IsDemoGymAsync(IServiceProvider sp, Gym gym, Guid demoOwner, CancellationToken ct) =>
        gym.GymCode.Value == DemoGymCode
        || await sp.GetRequiredService<TenantRegistryDbContext>().Gyms.AnyAsync(g => g.GymId == gym.Id && g.OwnerId == demoOwner, ct);

    private static async Task<Guid?> ResolveOwnerAggregateIdAsync(
        IServiceProvider services,
        ILogger logger,
        CancellationToken ct)
    {
        var ownerUserId = await IdentityDemoSupport.FindUserIdByEmailAsync(services, OwnerEmail, ct);
        if (ownerUserId is null)
        {
            logger.LogWarning("DemoGymSeeder: owner user {Email} not found — skipping (IdentityDevSeeder must run first)", OwnerEmail);
            return null;
        }

        // Ensure the Owner aggregate row exists and the user is linked. Gym.OwnerId
        // and gyms_registry.gyms.OwnerId both store the Owner aggregate id, NOT the
        // user id, so we must mint this before the Gym is created.
        var ownerAggregateId = await IdentityDemoSupport.EnsureOwnerAggregateAsync(
            services, new DemoOwnerProfile(OwnerEmail, "Demo Holdings", "owner@demo.local"), ct);
        if (ownerAggregateId is null)
            logger.LogWarning("DemoGymSeeder: failed to mint Owner aggregate for {Email} — skipping", OwnerEmail);

        return ownerAggregateId;
    }

    private static async Task<Gym> EnsureGymAsync(
        GymsDbContext gymsCtx,
        Guid ownerAggregateId,
        ILogger logger,
        CancellationToken ct)
    {
        // Each per-gym schema (g{N}_gyms.gyms) holds exactly ONE gym row by design,
        // so taking the first tenant-scoped row is the right anchor for the seeder.
        // Matching by OwnerId/code would miss rows whose OwnerId points at a deleted
        // user from a legacy bootstrap, leading to duplicate "FirstGym" inserts.
        var existing = await gymsCtx.Gyms.FirstOrDefaultAsync(ct);
        if (existing is not null)
            return existing;

        var gym = CreateDemoGym(ownerAggregateId);

        gym.Approve();
        gymsCtx.Gyms.Add(gym);
        await gymsCtx.SaveChangesAsync(ct);
        logger.LogInformation("DemoGymSeeder: created gym {GymId} ({Code})", gym.Id, DemoGymCode);
        return gym;
    }

    /// <summary>
    /// Cross-tenant registry: ensure OwnerId == owner aggregate id (legacy data
    /// had the user id here, which broke owner-scoped middleware lookups).
    /// </summary>
    private static async Task AlignRegistryOwnerAsync(
        IServiceProvider sp,
        Guid gymId,
        Guid ownerAggregateId,
        CancellationToken ct)
    {
        var registryDb = sp.GetRequiredService<TenantRegistryDbContext>();
        var reg = await registryDb.Gyms.FirstOrDefaultAsync(g => g.GymId == gymId, ct);
        if (reg is null || reg.OwnerId == ownerAggregateId)
            return;

        reg.OwnerId = ownerAggregateId;
        await registryDb.SaveChangesAsync(ct);
    }

    private static async Task EnsureGymDefaultsAsync(GymsDbContext gymsCtx, Guid gymId, CancellationToken ct)
    {
        if (!await gymsCtx.GymSessionPolicies.AnyAsync(p => p.GymId == gymId, ct))
            gymsCtx.GymSessionPolicies.Add(GymSessionPolicy.Create(gymId));

        if (await gymsCtx.GymSections.AnyAsync(s => s.GymId == gymId, ct))
            return;

        gymsCtx.GymSections.Add(GymSection.Create(gymId, SectionType.Mens, "Men's Section"));
        gymsCtx.GymSections.Add(GymSection.Create(gymId, SectionType.Womens, "Women's Section"));
    }

    private static async Task EnsureStaffRolesAsync(
        IServiceProvider services,
        GymsDbContext gymsCtx,
        Guid gymId,
        CancellationToken ct)
    {
        foreach (var (email, role) in StaffSeeds)
        {
            var userId = await IdentityDemoSupport.FindUserIdByEmailAsync(services, email, ct);
            if (userId is null) continue;

            var exists = await gymsCtx.StaffRoles.AnyAsync(r => r.GymId == gymId && r.UserId == userId.Value, ct);
            if (!exists)
                gymsCtx.StaffRoles.Add(StaffRole.Create(gymId, userId.Value, role));
        }
    }

    private static async Task EnsureProSubscriptionAsync(
        BillingDbContext billingCtx,
        Guid gymId,
        ILogger logger,
        CancellationToken ct)
    {
        if (await billingCtx.GymSubscriptions.AnyAsync(s => s.GymId == gymId, ct))
            return;

        billingCtx.GymSubscriptions.Add(GymSubscription.Create(
            new GymSubscriptionDetails { GymId = gymId, PlanId = BillingSeedData.ProPlanId }));
        await billingCtx.SaveChangesAsync(ct);
        logger.LogInformation("DemoGymSeeder: subscribed gym {GymId} to Pro plan", gymId);
    }

    /// <summary>
    /// Trainees must be registered in gym_members BEFORE the Identity link so the
    /// auto-generated MemberNumber flows into user_gym_memberships.member_number.
    /// Without this the trainee app QR check-in screen shows "no member number".
    /// </summary>
    private static async Task<Dictionary<string, string>> RegisterTraineesAsync(
        IServiceProvider services,
        GymsDbContext gymsCtx,
        Gym gym,
        CancellationToken ct)
    {
        var memberDirectory = services.GetRequiredService<IGymMemberDirectory>();
        var traineeNumbers = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

        foreach (var (email, _, section) in MembershipSeeds.Where(s => s.Role == UserRole.Trainee))
        {
            var traineeId = await IdentityDemoSupport.FindUserIdByEmailAsync(services, email, ct);
            if (traineeId is null) continue;

            var assigned = await memberDirectory.RegisterAsync(
                new GymMemberRegistration(gym.Id, traineeId.Value, PreferredNumber: null, section), ct);
            traineeNumbers[email] = assigned;

            // Mirror member into the Gym.MemberIds JSON so IsActiveMemberAsync
            // (which reads the JSON column, not gym_members) returns true.
            // AddMember is the authoritative path; gym_members alone leaves
            // /me/* endpoints returning NOT_A_MEMBER_OF_GYM.
            var memberId = new MemberId(traineeId.Value);
            if (!gym.MemberIds.Contains(memberId))
                gym.AddMember(memberId);
        }
        await gymsCtx.SaveChangesAsync(ct);

        return traineeNumbers;
    }

    private static async Task LinkMembershipsAsync(
        IServiceProvider services,
        Guid gymId,
        IReadOnlyDictionary<string, string> traineeNumbers,
        CancellationToken ct)
    {
        foreach (var (email, role, section) in MembershipSeeds)
        {
            traineeNumbers.TryGetValue(email, out var memberNumber);
            var link = new DemoGymLink
            {
                Email = email,
                GymId = gymId,
                Role = role,
                Section = section,
                MemberNumber = memberNumber
            };
            await IdentityDemoSupport.LinkUserToGymAsync(services, link, ct);
        }
    }

    private static Gym CreateDemoGym(Guid ownerId) =>
        Gym.Create(
            ownerId,
            new GymDetails
            {
                Name = "FirstGym",
                Description = "Default demo gym seeded for development",
                Address = new Address(
                    Street: "1 El-Tahrir St",
                    City: "Cairo",
                    State: "Cairo",
                    Country: "EG",
                    ZipCode: "11511"),
                ContactInfo = new ContactInfo(
                    Email: "info@demogym.local",
                    Phone: "+20223456789"),
                GymCode = GymCode.Create(DemoGymCode)
            });
}
