using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Records;

/// <summary>
/// Two requests can each hold a row the other one needs (a deadlock). The database stops one of them
/// and says "run it again": the person used to see "something went wrong" instead.
/// </summary>
public sealed class TwoChangesWaitingForEachOtherTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public TwoChangesWaitingForEachOtherTests(IntegrationTestWebAppFactory factory) : base(factory) =>
        _shelf = RecordShelf.Of<SchedulingDbContext>(factory);

    private Session Booked() => Session.Create(
        new SessionParticipants(Gym, Coach, Member), new SessionSchedule(Day, new TimeOnly(18, 0), 60), SessionType.PersonalTraining);

    [Fact]
    public async Task The_one_the_database_stops_is_done_again_and_nothing_is_lost()
    {
        var ids = new[] { (await _shelf.PutAsync(Booked)).Id, (await _shelf.PutAsync(Booked)).Id }.Order().ToArray();
        var db = GetService<SchedulingDbContext>();
        foreach (var session in await db.Sessions.Where(s => ids.Contains(s.Id)).ToListAsync())
            session.Confirm(Day.AddDays(-1).ToDateTime(TimeOnly.MinValue)).IsSuccess.Should().BeTrue();

        await using var other = new SqlConnection(db.Database.GetConnectionString());
        await other.OpenAsync();
        await using var change = (SqlTransaction)await other.BeginTransactionAsync();
        await WriteNoteAsync(change, ids[1]);
        var saving = db.SaveChangesAsync(); // holds the first row and waits for the second
        await Task.Delay(TimeSpan.FromSeconds(1));
        await WriteNoteAsync(change, ids[0]); // and this one waits for the first
        await change.CommitAsync();
        await saving;

        await using var scope = Factory.Services.CreateAsyncScope();
        var kept = await scope.ServiceProvider.GetRequiredService<SchedulingDbContext>().Sessions.Where(s => ids.Contains(s.Id)).ToListAsync();
        kept.Should().OnlyContain(s => s.Status == SessionStatus.Confirmed && s.Focus == "other");
    }

    /// <summary>Another request's change; the database never stops this one.</summary>
    private static async Task WriteNoteAsync(SqlTransaction change, Guid sessionId)
    {
        await using var command = change.Connection.CreateCommand();
        command.Transaction = change;
        command.CommandText = "SET DEADLOCK_PRIORITY HIGH; UPDATE scheduling.sessions SET Focus = 'other' WHERE Id = @id";
        command.Parameters.AddWithValue("@id", sessionId);
        await command.ExecuteNonQueryAsync();
    }
}
