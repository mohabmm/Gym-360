using GymApp.Common.Domain;

namespace GymApp.Modules.Scheduling.IntegrationEvents;

/// <summary>pt.voice_session_log: the coach left a voice report on a session that had none; its member may hear it.</summary>
public sealed record SessionVoiceReportLeftIntegrationEvent(Guid SessionId, Guid TrainerId, Guid MemberId, Guid GymId) : IIntegrationEvent;
