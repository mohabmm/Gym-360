using GymApp.Modules.Nutrition.Domain.Entities;
using GymApp.Modules.Nutrition.Domain.Repositories;
using GymApp.Modules.Nutrition.Domain.ValueObjects;
using GymApp.Modules.Nutrition.Infrastructure.Persistence;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Nutrition.Infrastructure.Repositories;

internal sealed class WaterLogRepository : IWaterLogRepository
{
    private const int MaxUpsertAttempts = 8;
    private const int SqlDeadlockErrorNumber = 1205;
    private const int SqlLockTimeoutErrorNumber = 1222;

    private readonly NutritionDbContext _dbContext;

    public WaterLogRepository(NutritionDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<WaterLog?> GetByUserAndDateAsync(
        Guid userId,
        Guid gymId,
        DateOnly date,
        CancellationToken cancellationToken = default)
    {
        return await _dbContext.WaterLogs
            .Include(w => w.Entries)
            .FirstOrDefaultAsync(
                w => w.UserId == userId && w.GymId == gymId && w.Date == date,
                cancellationToken);
    }

    public async Task AddAsync(WaterLog waterLog, CancellationToken cancellationToken = default)
    {
        await _dbContext.WaterLogs.AddAsync(waterLog, cancellationToken);
    }

    // SQL Server unique index IX_water_logs_user_date enforces one row per
    // (UserId, Date). Concurrent first-of-day calls race: each finds no
    // existing row, each Adds, but only one INSERT survives. Later ones race on
    // the total (a concurrency token). The losers catch DbUpdateException, then
    // reload and append on the surviving row.
    public Task<WaterLog> UpsertAndAppendEntryAsync(
        WaterIntake intake,
        CancellationToken cancellationToken = default) =>
        TryUntilSavedAsync(async () =>
        {
            var waterLog = await FindOrAddDailyLogAsync(intake, cancellationToken);
            AppendEntry(waterLog, intake.AmountMl);
            return waterLog;
        }, cancellationToken);

    public Task<bool> TakeBackEntryAsync(Guid userId, Guid entryId, CancellationToken cancellationToken = default) =>
        TryUntilSavedAsync(async () =>
        {
            var waterLog = await _dbContext.WaterLogs
                .Include(w => w.Entries)
                .FirstOrDefaultAsync(w => w.UserId == userId && w.Entries.Any(e => e.Id == entryId), cancellationToken);
            return waterLog is not null && waterLog.TakeBack(entryId).IsSuccess;
        }, cancellationToken);

    /// <summary>Makes <paramref name="change"/> on the day as it is now, again when another change to it came first.</summary>
    private async Task<T> TryUntilSavedAsync<T>(Func<Task<T>> change, CancellationToken cancellationToken)
    {
        for (var attempt = 0; attempt < MaxUpsertAttempts; attempt++)
        {
            try
            {
                var changed = await change();
                await _dbContext.SaveChangesAsync(cancellationToken);
                return changed;
            }
            catch (Exception ex) when (IsRetryableConcurrencyError(ex) && attempt < MaxUpsertAttempts - 1)
            {
                // The refused day and its glass are forgotten, so the next try reads the day as it is
                // now and changes it once.
                _dbContext.ChangeTracker.Clear();
                // Jittered backoff to spread deadlock retries.
                await Task.Delay(Random.Shared.Next(15, 80 * (attempt + 1)), cancellationToken);
            }
        }

        throw new InvalidOperationException(
            $"WaterLog upsert failed after {MaxUpsertAttempts} attempts due to concurrent writes.");
    }

    private async Task<WaterLog> FindOrAddDailyLogAsync(WaterIntake intake, CancellationToken cancellationToken)
    {
        var waterLog = await GetByUserAndDateAsync(intake.UserId, intake.GymId, intake.Date, cancellationToken);
        if (waterLog is not null)
            return waterLog;

        waterLog = WaterLog.Create(intake.UserId, intake.GymId, intake.Date);
        await _dbContext.WaterLogs.AddAsync(waterLog, cancellationToken);
        return waterLog;
    }

    private static void AppendEntry(WaterLog waterLog, int amountMl)
    {
        var addResult = waterLog.AddEntry(amountMl);
        if (addResult.IsFailure)
            throw new InvalidOperationException(addResult.Error.Name);
    }

    private static bool IsRetryableConcurrencyError(Exception ex)
    {
        if (ex is DbUpdateException) return true;
        for (var e = (Exception?)ex; e is not null; e = e.InnerException)
            if (IsDeadlockOrLockTimeout(e))
                return true;
        return false;
    }

    // SQL Server deadlock (1205) and lock-request timeout (1222)
    private static bool IsDeadlockOrLockTimeout(Exception ex) =>
        ex is SqlException { Number: SqlDeadlockErrorNumber or SqlLockTimeoutErrorNumber };
}
