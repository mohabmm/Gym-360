using GymApp.Common.Application.Abstractions;
using GymApp.Common.Application.Backup;
using GymApp.Common.Application.Media;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Api.Startup.StartOver;

/// <summary>
/// Carries out a <see cref="StartOverRequest"/> once: finds the two accounts, keeps a copy of the
/// database, deletes, then removes the files. Asked again, or when not exactly one member and one
/// coach fit, it changes nothing.
/// </summary>
internal static class StartOverRunner
{
    /// <summary>True when it was carried out now.</summary>
    public static async Task<bool> RunAsync(IServiceProvider services, StartOverRequest request, CancellationToken cancellationToken = default)
    {
        using var scope = services.CreateScope();
        var sp = scope.ServiceProvider;
        var logger = sp.GetRequiredService<ILoggerFactory>().CreateLogger(typeof(StartOverRunner));
        var database = new StartOverDatabase(sp.GetRequiredService<IConfiguration>().GetConnectionString("Database")!);

        if (request.IsOverAt(sp.GetRequiredService<IDateTimeProvider>().UtcNow) || await database.IsDoneAsync(request.Key, cancellationToken))
            return false;

        var accounts = await database.CandidatesAsync(request, cancellationToken);
        var (members, coaches) = (accounts.Where(request.Member.Fits).ToList(), accounts.Where(request.Coach.Fits).ToList());
        if (members.Count != 1 || coaches.Count != 1)
        {
            logger.LogInformation("Start over {Key}: {Members} members and {Coaches} coaches fit, nothing done.", request.Key, members.Count, coaches.Count);
            return false;
        }

        Guid[] people = [members[0].Id, coaches[0].Id];
        var photos = await OwnPhotosAsync(sp, people, cancellationToken);
        await sp.GetRequiredService<IDatabaseBackup>().KeepAsync(request.Key, cancellationToken);
        var result = await database.EraseAsync(request.Key, people, cancellationToken);
        logger.LogWarning("Start over {Key}: done. Rows per table: {@Rows}", request.Key, result.Rows);

        await LockOutAsync(sp, people, cancellationToken);
        await DeleteFilesAsync(sp.GetRequiredService<IMediaStorage>().DeleteAsync, [.. photos, .. result.Photos], logger);
        await DeleteFilesAsync(sp.GetRequiredService<IAudioStorage>().DeleteAsync, result.Recordings, logger);
        return true;
    }

    private static async Task<List<string>> OwnPhotosAsync(IServiceProvider sp, Guid[] people, CancellationToken cancellationToken)
    {
        var users = sp.GetRequiredService<IUserRepository>();
        var keys = new List<string>();
        foreach (var id in people)
        {
            if (await users.GetByIdAsync(id, cancellationToken) is { } person
                && await users.OwnPhotoKeyAsync(person, cancellationToken) is { } key)
                keys.Add(key);
        }

        return keys;
    }

    /// <summary>A phone still signed in to a deleted account is refused at once, not when its token runs out.</summary>
    private static async Task LockOutAsync(IServiceProvider sp, Guid[] people, CancellationToken cancellationToken)
    {
        var lockout = sp.GetRequiredService<IUserLockoutCache>();
        foreach (var id in people)
            await lockout.MarkDeletedAsync(id, cancellationToken);
    }

    /// <summary>Their rows are gone by now, so one file that cannot be deleted must not keep the others.</summary>
    private static async Task DeleteFilesAsync(
        Func<string, CancellationToken, Task> delete, IReadOnlyList<string> keys, ILogger logger)
    {
        foreach (var key in keys)
        {
            try
            {
                await delete(key, CancellationToken.None);
            }
            catch (IOException ex)
            {
                logger.LogError(ex, "Start over: the file {Key} is left on the disk.", key);
            }
        }
    }
}
