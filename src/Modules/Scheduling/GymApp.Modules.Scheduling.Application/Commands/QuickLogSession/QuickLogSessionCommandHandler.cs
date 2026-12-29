using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Scheduling.Application.Abstractions;
using GymApp.Modules.Scheduling.Application.Contracts;
using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Errors;
using GymApp.Modules.Scheduling.Domain.Repositories;
using GymApp.Modules.Scheduling.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Scheduling.Application.Commands.QuickLogSession;

internal sealed class QuickLogSessionCommandHandler : ICommandHandler<QuickLogSessionCommand, QuickLogSessionResult>
{
    /// <summary>A second tap within this window returns the session just logged instead of logging another.</summary>
    internal static readonly TimeSpan DoubleTapWindow = TimeSpan.FromMinutes(5);

    private readonly QuickLogStateLoader _state;
    private readonly ISessionRepository _sessions;
    private readonly IFeatureFlagService _featureFlags;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly ISchedulingUnitOfWork _unitOfWork;

    public QuickLogSessionCommandHandler(
        QuickLogStateLoader state,
        ISessionRepository sessions,
        IFeatureFlagService featureFlags,
        IIntegrationEventPublisher integrationEvents,
        ISchedulingUnitOfWork unitOfWork)
    {
        _state = state;
        _sessions = sessions;
        _featureFlags = featureFlags;
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
    }

    public Task<Result<QuickLogSessionResult>> Handle(QuickLogSessionCommand request, CancellationToken cancellationToken) =>
        SameMoment.RunAsync(() => HandleOnceAsync(request, cancellationToken));

    private async Task<Result<QuickLogSessionResult>> HandleOnceAsync(QuickLogSessionCommand request, CancellationToken cancellationToken)
    {
        if (!await _featureFlags.IsEnabledAsync(request.GymId, FeatureKeys.PtDualSessionLogging, cancellationToken))
            return Result.Failure<QuickLogSessionResult>(FeatureFlagErrors.FeatureDisabled(FeatureKeys.PtDualSessionLogging));

        var (nowLocal, schedule, remaining, recent, turn) = await _state.LoadAsync(request, DoubleTapWindow, cancellationToken);
        if (recent is not null)
            return AlreadyLogged(recent, remaining);

        if ((QuickLogSchedule.Check(schedule, nowLocal) ?? NothingLeft(remaining)) is { } refusal)
            return Result.Failure<QuickLogSessionResult>(refusal);
        if (await OverlapToAskAboutAsync(request, schedule, cancellationToken) is { } overlap)
            return Result.Failure<QuickLogSessionResult>(overlap);

        var notes = string.IsNullOrWhiteSpace(request.Notes) ? null : request.Notes.Trim();
        var session = Session.LogCompleted(new QuickLog(QuickLogStateLoader.ParticipantsOf(request), schedule, notes)
        {
            Id = await _state.SessionIdAsync(request, schedule, cancellationToken),
        });

        await _sessions.AddAsync(session, cancellationToken);

        // Same event as a normal completion: Billing deducts the package session (and fires
        // 3/1-left and trial alerts), Communication asks the trainee to confirm, and Training
        // records the plan day when the coach picked one.
        _integrationEvents.EnqueueOnce(
            new SessionCompletedIntegrationEvent(
                session.Id, session.TrainerId, session.MemberId, session.GymId, PlanDayOf(request, schedule.Date), schedule.Date),
            turn.Id());
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        return Result.Success(new QuickLogSessionResult(
            session.Id, remaining.GetValueOrDefault() - 1, AlreadyLogged: false, schedule.Date, schedule.Time));
    }

    private static Error? NothingLeft(int? remaining) => remaining switch
    {
        null => SchedulingErrors.ClientNotAssignedToTrainer,
        <= 0 => SchedulingErrors.NoSessionsRemaining,
        _ => null,
    };

    private async Task<Error?> OverlapToAskAboutAsync(
        QuickLogSessionCommand request, SessionSchedule schedule, CancellationToken cancellationToken)
    {
        if (!request.AskIfOverlaps)
            return null;

        var other = await _state.FindOverlappingAsync(request, schedule, cancellationToken);
        return other is null
            ? null
            : SchedulingErrors.QuickLogOverlaps(new { date = other.ScheduledDate, startTime = other.ScheduledTime });
    }

    private static Result<QuickLogSessionResult> AlreadyLogged(Session session, int? remaining) =>
        Result.Success(new QuickLogSessionResult(
            session.Id, remaining ?? 0, AlreadyLogged: true, session.ScheduledDate, session.ScheduledTime));

    private static PlanDayLink? PlanDayOf(QuickLogSessionCommand request, DateOnly sessionDate) =>
        request.PlanDay is { } day ? new PlanDayLink(day.PlanId, day.DayKey.Trim(), sessionDate) : null;
}
