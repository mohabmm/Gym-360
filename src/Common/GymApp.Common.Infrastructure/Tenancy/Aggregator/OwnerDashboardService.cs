using System.Data;
using System.Data.Common;
using System.Text.RegularExpressions;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Application.Time;
using GymApp.Common.Infrastructure.Tenancy.Registry;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging;

namespace GymApp.Common.Infrastructure.Tenancy.Aggregator;

/// <summary>
/// Cross-tenant rollup for an Owner: walks gyms_registry and reads each gym's own schemas for
/// members, trainers, and the money and sessions of the last 30 days (gym-local days).
/// Voided payments, sessions the desk reversed and sessions that have not happened don't count.
///
/// SchemaPrefix is checked against ^g\d+$ before it is spliced into SQL. The result is kept in
/// memory for 5 minutes per owner, unless a gym could not be read.
/// </summary>
internal sealed class OwnerDashboardService : IOwnerDashboardService
{
    private const int Days = 30;
    private static readonly TimeSpan CacheTtl = TimeSpan.FromMinutes(5);
    private static readonly Regex SafePrefix = new(@"^g\d+$", RegexOptions.Compiled);

    private readonly TenantRegistryDbContext _registry;
    private readonly IMemoryCache _cache;
    private readonly ILogger<OwnerDashboardService> _logger;

    public OwnerDashboardService(
        TenantRegistryDbContext registry,
        IMemoryCache cache,
        ILogger<OwnerDashboardService> logger)
    {
        _registry = registry;
        _cache = cache;
        _logger = logger;
    }

    public async Task<OwnerDashboard> GetAsync(Guid ownerId, CancellationToken cancellationToken = default)
    {
        var cacheKey = $"owner-dashboard:{ownerId}";
        if (_cache.TryGetValue<OwnerDashboard>(cacheKey, out var cached) && cached is not null)
            return cached;

        var gyms = await _registry.Gyms.AsNoTracking()
            .Where(g => g.OwnerId == ownerId && g.Status == "Active")
            .OrderBy(g => g.SequentialNumber)
            .ToListAsync(cancellationToken);

        var isComplete = true;
        var rows = new List<OwnerDashboardGymRow>();
        foreach (var gym in gyms)
        {
            var row = await TryReadGymAsync(gym, cancellationToken);
            isComplete &= row is not null;
            rows.Add(row ?? new OwnerDashboardGymRow(gym.GymId, gym.Name, gym.SchemaPrefix, 0, 0, 0, 0));
        }

        var dashboard = AddUp(ownerId, rows);
        if (isComplete)
            _cache.Set(cacheKey, dashboard, CacheTtl);
        return dashboard;
    }

    private static OwnerDashboard AddUp(Guid ownerId, List<OwnerDashboardGymRow> rows) => new(
        OwnerId: ownerId,
        TotalGyms: rows.Count,
        TotalActiveMembers: rows.Sum(r => r.ActiveMembers),
        TotalTrainers: rows.Sum(r => r.Trainers),
        TotalRevenueLast30Days: rows.Sum(r => r.RevenueLast30Days),
        TotalSessionsLast30Days: rows.Sum(r => r.SessionsLast30Days),
        ByGym: rows);

    /// <summary>Null when this gym can't be read (e.g. a missing table); the owner's other gyms still show.</summary>
    private async Task<OwnerDashboardGymRow?> TryReadGymAsync(GymRegistration gym, CancellationToken cancellationToken)
    {
        if (!SafePrefix.IsMatch(gym.SchemaPrefix))
            throw new InvalidOperationException($"Refusing to query gym with unsafe prefix '{gym.SchemaPrefix}'.");

        try
        {
            return await ReadGymAsync(gym, cancellationToken);
        }
        catch (DbException ex)
        {
            _logger.LogError(ex, "OwnerDashboardService: gym {Prefix} could not be read; shown empty", gym.SchemaPrefix);
            return null;
        }
    }

    private async Task<OwnerDashboardGymRow> ReadGymAsync(GymRegistration gym, CancellationToken cancellationToken)
    {
        var connection = _registry.Database.GetDbConnection();
        if (connection.State != ConnectionState.Open)
            await connection.OpenAsync(cancellationToken);

        var today = GymCalendar.LocalDate(DateTime.UtcNow);
        var firstDay = today.AddDays(-Days);

        using var command = connection.CreateCommand();
        command.CommandText = RollupSql.Replace("{prefix}", gym.SchemaPrefix);
        AddParameter(command, "@gymId", gym.GymId);
        AddParameter(command, "@firstDay", firstDay.ToDateTime(TimeOnly.MinValue));
        AddParameter(command, "@today", today.ToDateTime(TimeOnly.MinValue));
        AddParameter(command, "@fromUtc", GymCalendar.StartOfDayUtc(firstDay));

        using var reader = await command.ExecuteReaderAsync(cancellationToken);
        await reader.ReadAsync(cancellationToken);
        return new OwnerDashboardGymRow(
            gym.GymId,
            gym.Name,
            gym.SchemaPrefix,
            reader.GetInt32(0),
            reader.GetInt32(1),
            reader.GetDecimal(2),
            reader.GetInt32(3));
    }

    private static void AddParameter(DbCommand command, string name, object value)
    {
        var parameter = command.CreateParameter();
        parameter.ParameterName = name;
        parameter.Value = value;
        command.Parameters.Add(parameter);
    }

    // The gym's roster is the MemberIds list on its own row (TrainerIds for its coaches: a coach the gym
    // removed still has the account's old membership); gym_members only holds extra details
    // (section, number, frozen) and has no row for many members. MemberConfirmation 4 = Reversed.
    private const string RollupSql = @"
SELECT
    (SELECT COUNT(*) FROM [{prefix}_gyms].gyms g CROSS APPLY OPENJSON(g.MemberIds) m
     WHERE g.Id = @gymId AND NOT EXISTS (
         SELECT 1 FROM [{prefix}_gyms].gym_members d
         WHERE d.MemberId = TRY_CAST(m.value AS UNIQUEIDENTIFIER) AND d.IsFrozen = 1)) AS ActiveMembers,
    (SELECT COUNT(*) FROM [{prefix}_gyms].gyms g CROSS APPLY OPENJSON(g.TrainerIds) t WHERE g.Id = @gymId) AS Trainers,
    ISNULL((SELECT SUM(p.amount) FROM [{prefix}_billing].payments p
            WHERE p.Status = 'Completed' AND p.PaidAt >= @fromUtc), 0) AS Revenue,
    (SELECT COUNT(*) FROM [{prefix}_scheduling].sessions s
     WHERE s.Status = 'Completed' AND s.MemberConfirmation <> 4
       AND s.ScheduledDate BETWEEN CAST(@firstDay AS DATE) AND CAST(@today AS DATE)) AS Sessions;";
}
