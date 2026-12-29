using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Commands.DeleteSessionExerciseLog;
using GymApp.Modules.Scheduling.Application.Commands.LogMemberSession;
using GymApp.Modules.Scheduling.Application.Commands.LogTrainerSession;
using GymApp.Modules.Scheduling.Application.Commands.UpdateSessionExerciseLog;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Tests.Application.Scheduling;

/// <summary>Only the session's coach changes what was trained; only its member rates it; and it is saved.</summary>
public sealed class SessionLogAccessTests
{
    private static readonly Guid Coach = Guid.NewGuid();
    private static readonly Guid Member = Guid.NewGuid();

    private readonly ISessionRepository _sessions = Substitute.For<ISessionRepository>();
    private readonly ISchedulingUnitOfWork _unitOfWork = Substitute.For<ISchedulingUnitOfWork>();
    private readonly Session _session = Session.LogCompleted(
        new SessionParticipants(Guid.NewGuid(), Coach, Member),
        new SessionSchedule(new DateOnly(2026, 12, 1), new TimeOnly(18, 0), 60),
        notes: null);
    private readonly IIntegrationEventPublisher _news = Substitute.For<IIntegrationEventPublisher>();
    private readonly SessionExerciseLog _bench;

    public SessionLogAccessTests()
    {
        _bench = _session.AddExerciseLog(new ExerciseLogDetails { ExerciseName = "Bench", OrderIndex = 0, Sets = 3, Reps = "10", Weight = 60m }).Value;
        _sessions.GetByIdAsync(_session.Id, Arg.Any<CancellationToken>()).Returns(_session);
    }

    private Task<Result> CorrectWeight(Guid by) =>
        new UpdateSessionExerciseLogCommandHandler(_sessions, _unitOfWork).Handle(
            new UpdateSessionExerciseLogCommand(_session.Id, _bench.Id, by, null, "Bench", null, 0, 3, "10", 65m, null), CancellationToken.None);

    private Task<Result> Delete(Guid by) =>
        new DeleteSessionExerciseLogCommandHandler(_sessions, _unitOfWork).Handle(
            new DeleteSessionExerciseLogCommand(_session.Id, _bench.Id, by), CancellationToken.None);

    private Task<Result> Rate(Guid by) =>
        Answer(new LogMemberSessionCommand(_session.Id, by, Rating: 5, PerceivedExertion: 10, "Hard", "Left knee", Satisfaction: 4));

    private Task<Result> Answer(LogMemberSessionCommand answer) =>
        new LogMemberSessionCommandHandler(_sessions, _news, _unitOfWork).Handle(answer, CancellationToken.None);

    private async Task ShouldBeSaved()
    {
        _sessions.Received(1).Update(_session);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Correcting_the_sets_one_by_one_is_kept()
    {
        var command = new UpdateSessionExerciseLogCommand(
            _session.Id, _bench.Id, Coach, null, "Bench", null, 0, 0, "", null, null, SetEntries: [new(10, 60m, null), new(8, 65m, null)]);

        (await new UpdateSessionExerciseLogCommandHandler(_sessions, _unitOfWork).Handle(command, default)).IsSuccess.Should().BeTrue();

        _bench.SetEntries.Select(s => (s.Reps, s.Weight)).Should().Equal((10, 60m), (8, 65m));
    }

    [Fact]
    public async Task The_coach_corrects_a_weight()
    {
        (await CorrectWeight(Coach)).IsSuccess.Should().BeTrue();

        _bench.Weight.Should().Be(65m);
        await ShouldBeSaved();
    }

    [Fact]
    public async Task The_coach_deletes_an_exercise()
    {
        (await Delete(Coach)).IsSuccess.Should().BeTrue();

        _session.ExerciseLogs.Should().BeEmpty();
        await ShouldBeSaved();
    }

    [Fact]
    public async Task Another_coach_can_do_neither()
    {
        var other = Guid.NewGuid();

        (await CorrectWeight(other)).Error.Should().Be(SchedulingErrors.NotSessionTrainer);
        (await Delete(other)).Error.Should().Be(SchedulingErrors.NotSessionTrainer);

        _session.ExerciseLogs.Single().Weight.Should().Be(60m);
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task The_member_rates_the_session()
    {
        (await Rate(Member)).IsSuccess.Should().BeTrue();

        _session.MemberLog.Should().BeEquivalentTo(new
        {
            Rating = 5, PerceivedExertion = 10, PersonalNotes = "Hard", Discomfort = "Left knee", Satisfaction = 4,
        });
        await ShouldBeSaved();
    }

    [Fact]
    public async Task A_note_is_passed_on_to_the_coach_and_a_tap_on_how_it_felt_is_not()
    {
        await Answer(new LogMemberSessionCommand(_session.Id, Member, null, PerceivedExertion: 9, null, null, null));
        _news.DidNotReceiveWithAnyArgs().Enqueue(default!);

        await Answer(new LogMemberSessionCommand(_session.Id, Member, null, PerceivedExertion: 9, "ركبتي وجعتني", null, null));

        _news.Received(1).Enqueue(new SessionNoteFromMemberIntegrationEvent(_session.Id, Coach, Member, _session.GymId) { Note = "ركبتي وجعتني" });
    }

    [Fact]
    public async Task Nobody_else_rates_it_for_them()
    {
        (await Rate(Coach)).Error.Should().Be(SchedulingErrors.NotSessionOwner);

        _session.MemberLog.Should().BeNull();
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task The_coachs_recap_is_kept_word_for_word()
    {
        var recap = new LogTrainerSessionCommand(
            _session.Id, Coach, "Bench, row", "As planned", 4, "Good depth", "Elbows in", "Core", "Add 2.5 kg", AttendanceConfirmed: true);

        await new LogTrainerSessionCommandHandler(_sessions, _unitOfWork).Handle(recap, CancellationToken.None);

        _session.TrainerLog.Should().BeEquivalentTo(recap, o => o.Excluding(r => r.TrainerId));
        await ShouldBeSaved();
    }
}
