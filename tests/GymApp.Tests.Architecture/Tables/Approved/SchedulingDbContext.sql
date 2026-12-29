IF SCHEMA_ID(N'scheduling') IS NULL EXEC(N'CREATE SCHEMA [scheduling];');
GO


CREATE TABLE [scheduling].[sessions] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [ScheduledDate] date NOT NULL,
    [ScheduledTime] time NOT NULL,
    [DurationMinutes] int NOT NULL,
    [SessionType] nvarchar(30) NOT NULL,
    [Focus] nvarchar(500) NULL,
    [DayLabel] nvarchar(40) NULL,
    [Status] nvarchar(30) NOT NULL,
    [IsRecurring] bit NOT NULL DEFAULT CAST(0 AS bit),
    [RecurrenceRule] nvarchar(200) NULL,
    [CancellationReason] nvarchar(500) NULL,
    [CancelledAt] datetime2 NULL,
    [CreatedAt] datetime2 NOT NULL,
    [IsQuickLog] bit NOT NULL DEFAULT CAST(0 AS bit),
    [MemberConfirmation] int NOT NULL DEFAULT 0,
    [MemberRespondedAt] datetime2 NULL,
    [DisputeReason] nvarchar(500) NULL,
    [TakenBackBy] uniqueidentifier NULL,
    CONSTRAINT [PK_sessions] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [scheduling].[trainer_availabilities] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [SessionDurationMinutes] int NOT NULL DEFAULT 60,
    [BufferMinutes] int NOT NULL DEFAULT 15,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_trainer_availabilities] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [scheduling].[session_exercise_logs] (
    [Id] uniqueidentifier NOT NULL,
    [SessionId] uniqueidentifier NOT NULL,
    [ExerciseId] uniqueidentifier NULL,
    [ExerciseName] nvarchar(200) NOT NULL,
    [ExerciseNameAr] nvarchar(200) NULL,
    [OrderIndex] int NOT NULL,
    [Sets] int NOT NULL,
    [Reps] nvarchar(50) NOT NULL,
    [Weight] decimal(8,2) NULL,
    [Notes] nvarchar(1000) NULL,
    [TargetSets] int NULL,
    [TargetReps] nvarchar(50) NULL,
    [TargetWeight] decimal(8,2) NULL,
    [TargetSeconds] int NULL,
    [Measure] int NOT NULL DEFAULT 0,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NULL,
    [SetEntries] nvarchar(max) NULL,
    CONSTRAINT [PK_session_exercise_logs] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_session_exercise_logs_sessions_SessionId] FOREIGN KEY ([SessionId]) REFERENCES [scheduling].[sessions] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [scheduling].[session_member_logs] (
    [Id] uniqueidentifier NOT NULL,
    [SessionId] uniqueidentifier NOT NULL,
    [Rating] int NULL,
    [PerceivedExertion] int NOT NULL,
    [PersonalNotes] nvarchar(2000) NULL,
    [Discomfort] nvarchar(1000) NULL,
    [Satisfaction] int NULL,
    [LoggedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_session_member_logs] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_session_member_logs_sessions_SessionId] FOREIGN KEY ([SessionId]) REFERENCES [scheduling].[sessions] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [scheduling].[session_trainer_logs] (
    [Id] uniqueidentifier NOT NULL,
    [SessionId] uniqueidentifier NOT NULL,
    [ExercisesPerformed] nvarchar(4000) NOT NULL,
    [ActualVsPlanned] nvarchar(2000) NULL,
    [ClientEffortRating] int NOT NULL,
    [Feedback] nvarchar(2000) NULL,
    [TechniqueNotes] nvarchar(2000) NULL,
    [AreasToImprove] nvarchar(2000) NULL,
    [NextSessionFocus] nvarchar(500) NULL,
    [AttendanceConfirmed] bit NOT NULL,
    [LoggedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_session_trainer_logs] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_session_trainer_logs_sessions_SessionId] FOREIGN KEY ([SessionId]) REFERENCES [scheduling].[sessions] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [scheduling].[session_voice_notes] (
    [Id] uniqueidentifier NOT NULL,
    [SessionId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [StorageKey] nvarchar(200) NOT NULL,
    [ContentType] nvarchar(50) NOT NULL,
    [DurationSeconds] int NOT NULL,
    [Transcript] nvarchar(4000) NULL,
    [TranscriptStatus] nvarchar(20) NOT NULL,
    [TranscriptEdited] bit NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NULL,
    CONSTRAINT [PK_session_voice_notes] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_session_voice_notes_sessions_SessionId] FOREIGN KEY ([SessionId]) REFERENCES [scheduling].[sessions] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [scheduling].[availability_slots] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerAvailabilityId] uniqueidentifier NOT NULL,
    [DayOfWeek] int NOT NULL,
    [StartTime] time NOT NULL,
    [EndTime] time NOT NULL,
    [IsActive] bit NOT NULL DEFAULT CAST(1 AS bit),
    CONSTRAINT [PK_availability_slots] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_availability_slots_trainer_availabilities_TrainerAvailabilityId] FOREIGN KEY ([TrainerAvailabilityId]) REFERENCES [scheduling].[trainer_availabilities] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [scheduling].[blocked_dates] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerAvailabilityId] uniqueidentifier NOT NULL,
    [Date] date NOT NULL,
    [Reason] nvarchar(500) NULL,
    [AutoNotifyClients] bit NOT NULL DEFAULT CAST(0 AS bit),
    CONSTRAINT [PK_blocked_dates] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_blocked_dates_trainer_availabilities_TrainerAvailabilityId] FOREIGN KEY ([TrainerAvailabilityId]) REFERENCES [scheduling].[trainer_availabilities] ([Id]) ON DELETE CASCADE
);
GO


CREATE INDEX [IX_availability_slots_availability_day] ON [scheduling].[availability_slots] ([TrainerAvailabilityId], [DayOfWeek]);
GO


CREATE UNIQUE INDEX [IX_blocked_dates_availability_date] ON [scheduling].[blocked_dates] ([TrainerAvailabilityId], [Date]);
GO


CREATE INDEX [IX_session_exercise_logs_session_order] ON [scheduling].[session_exercise_logs] ([SessionId], [OrderIndex]);
GO


CREATE UNIQUE INDEX [IX_session_member_logs_session] ON [scheduling].[session_member_logs] ([SessionId]);
GO


CREATE UNIQUE INDEX [IX_session_trainer_logs_session] ON [scheduling].[session_trainer_logs] ([SessionId]);
GO


CREATE INDEX [IX_session_voice_notes_MemberId] ON [scheduling].[session_voice_notes] ([MemberId]);
GO


CREATE UNIQUE INDEX [IX_session_voice_notes_SessionId] ON [scheduling].[session_voice_notes] ([SessionId]);
GO


CREATE INDEX [IX_sessions_gym_status] ON [scheduling].[sessions] ([GymId], [Status]);
GO


CREATE INDEX [IX_sessions_member_date] ON [scheduling].[sessions] ([MemberId], [ScheduledDate]);
GO


CREATE INDEX [IX_sessions_trainer_date] ON [scheduling].[sessions] ([TrainerId], [ScheduledDate]);
GO


CREATE UNIQUE INDEX [IX_trainer_availabilities_trainer_gym] ON [scheduling].[trainer_availabilities] ([TrainerId], [GymId]);
GO
