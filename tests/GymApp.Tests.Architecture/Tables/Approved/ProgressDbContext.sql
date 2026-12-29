IF SCHEMA_ID(N'progress') IS NULL EXEC(N'CREATE SCHEMA [progress];');
GO


CREATE TABLE [progress].[body_metric_entries] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Date] date NOT NULL,
    [Weight] decimal(8,2) NULL,
    [WeightUnit] nvarchar(10) NOT NULL,
    [BodyFatPercentage] decimal(5,2) NULL,
    [measurement_chest] decimal(6,2) NULL,
    [measurement_waist] decimal(6,2) NULL,
    [measurement_hips] decimal(6,2) NULL,
    [measurement_left_arm] decimal(6,2) NULL,
    [measurement_right_arm] decimal(6,2) NULL,
    [measurement_left_thigh] decimal(6,2) NULL,
    [measurement_right_thigh] decimal(6,2) NULL,
    [measurement_left_calf] decimal(6,2) NULL,
    [measurement_right_calf] decimal(6,2) NULL,
    [measurement_neck] decimal(6,2) NULL,
    [measurement_unit] nvarchar(10) NULL,
    [composition_height_cm] decimal(5,1) NULL,
    [composition_skeletal_muscle_kg] decimal(6,2) NULL,
    [composition_body_water_kg] decimal(6,2) NULL,
    [Source] nvarchar(20) NOT NULL,
    [LoggedBy] uniqueidentifier NOT NULL,
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_body_metric_entries] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [progress].[progress_goals] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Goal] nvarchar(20) NOT NULL,
    [TargetWeight] decimal(8,2) NULL,
    [SetBy] uniqueidentifier NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    [EventType] nvarchar(20) NULL,
    [EventDate] date NULL,
    [EventLabel] nvarchar(40) NULL,
    [ExpectedMinKg] decimal(5,2) NULL,
    [ExpectedMaxKg] decimal(5,2) NULL,
    [ExpectedSetBy] uniqueidentifier NULL,
    [ExpectedForGoal] nvarchar(20) NULL,
    [ExpectedForDate] date NULL,
    [ExpectedSetAt] datetime2 NULL,
    CONSTRAINT [PK_progress_goals] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [progress].[progress_photos] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [PhotoUrl] nvarchar(2000) NOT NULL,
    [ThumbnailUrl] nvarchar(2000) NOT NULL,
    [Angle] nvarchar(10) NOT NULL,
    [Date] date NOT NULL,
    [IsSharedWithTrainer] bit NOT NULL DEFAULT CAST(0 AS bit),
    [Notes] nvarchar(500) NULL,
    [CreatedAt] datetime2 NOT NULL,
    [StorageKey] nvarchar(120) NULL,
    CONSTRAINT [PK_progress_photos] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [progress].[streaks] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [CurrentStreak] int NOT NULL,
    [LongestStreak] int NOT NULL,
    [StreakType] nvarchar(20) NOT NULL,
    [LastActivityDate] date NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_streaks] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [progress].[success_stories] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NULL,
    [Goal] nvarchar(20) NULL,
    [BeforePhotoId] uniqueidentifier NOT NULL,
    [AfterPhotoId] uniqueidentifier NOT NULL,
    [Weeks] int NOT NULL,
    [WeightChangeKg] decimal(6,2) NULL,
    [DisplayName] nvarchar(40) NULL,
    [ConsentText] nvarchar(1000) NOT NULL,
    [ConsentGrantedAt] datetime2 NOT NULL,
    [Status] nvarchar(20) NOT NULL,
    [ModeratedBy] uniqueidentifier NULL,
    [ModeratedAt] datetime2 NULL,
    [WithdrawnAt] datetime2 NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_success_stories] PRIMARY KEY ([Id])
);
GO


CREATE UNIQUE INDEX [IX_body_metric_entries_user_date] ON [progress].[body_metric_entries] ([UserId], [Date]);
GO


CREATE INDEX [IX_body_metric_entries_user_gym] ON [progress].[body_metric_entries] ([UserId], [GymId]);
GO


CREATE UNIQUE INDEX [IX_progress_goals_user_gym] ON [progress].[progress_goals] ([UserId], [GymId]);
GO


CREATE INDEX [IX_progress_photos_user_date] ON [progress].[progress_photos] ([UserId], [Date]);
GO


CREATE INDEX [IX_progress_photos_user_gym] ON [progress].[progress_photos] ([UserId], [GymId]);
GO


CREATE UNIQUE INDEX [IX_streaks_user_gym_type] ON [progress].[streaks] ([UserId], [GymId], [StreakType]);
GO


CREATE INDEX [IX_success_stories_gym_status] ON [progress].[success_stories] ([GymId], [Status]);
GO


CREATE INDEX [IX_success_stories_user_gym] ON [progress].[success_stories] ([UserId], [GymId]);
GO
