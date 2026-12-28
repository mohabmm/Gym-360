IF SCHEMA_ID(N'gamification') IS NULL EXEC(N'CREATE SCHEMA [gamification];');
GO


CREATE TABLE [gamification].[leaderboard_opt_outs] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [ShowOnLeaderboard] bit NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_leaderboard_opt_outs] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gamification].[member_leaderboards] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [period_month] int NOT NULL,
    [period_year] int NOT NULL,
    [LeaderboardType] nvarchar(30) NOT NULL,
    [RecalculatedAt] datetime2 NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_member_leaderboards] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gamification].[trainer_monthly_scores] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [Month] int NOT NULL,
    [Year] int NOT NULL,
    [AggregatedScore] decimal(10,2) NOT NULL,
    [TotalRatings] int NOT NULL,
    [UniqueClients] int NOT NULL,
    [SessionCount] int NOT NULL,
    [NormalizedScore] decimal(10,4) NOT NULL,
    [IsCoachOfTheMonth] bit NOT NULL,
    [CalculatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_trainer_monthly_scores] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gamification].[trainer_public_profiles] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [DisplayRating] decimal(3,2) NOT NULL,
    [CoachOfTheMonthCount] int NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_trainer_public_profiles] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gamification].[trainer_ratings] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [ClientId] uniqueidentifier NOT NULL,
    [SessionId] uniqueidentifier NOT NULL,
    [Stars] int NOT NULL,
    [Comment] nvarchar(1000) NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_trainer_ratings] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gamification].[leaderboard_entries] (
    [Id] uniqueidentifier NOT NULL,
    [LeaderboardId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [Rank] int NOT NULL,
    [Score] decimal(10,2) NOT NULL,
    [Delta] decimal(10,2) NULL,
    [IsOptedIn] bit NOT NULL,
    CONSTRAINT [PK_leaderboard_entries] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_leaderboard_entries_member_leaderboards_LeaderboardId] FOREIGN KEY ([LeaderboardId]) REFERENCES [gamification].[member_leaderboards] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [gamification].[testimonials] (
    [Id] uniqueidentifier NOT NULL,
    [ProfileId] uniqueidentifier NOT NULL,
    [CommentText] nvarchar(2000) NOT NULL,
    [IsApproved] bit NOT NULL,
    [ModeratedBy] uniqueidentifier NULL,
    [ModeratedAt] datetime2 NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_testimonials] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_testimonials_trainer_public_profiles_ProfileId] FOREIGN KEY ([ProfileId]) REFERENCES [gamification].[trainer_public_profiles] ([Id]) ON DELETE CASCADE
);
GO


CREATE INDEX [IX_leaderboard_entries_LeaderboardId] ON [gamification].[leaderboard_entries] ([LeaderboardId]);
GO


CREATE INDEX [IX_leaderboard_entries_MemberId] ON [gamification].[leaderboard_entries] ([MemberId]);
GO


CREATE UNIQUE INDEX [IX_leaderboard_opt_outs_UserId_GymId] ON [gamification].[leaderboard_opt_outs] ([UserId], [GymId]);
GO


CREATE INDEX [IX_member_leaderboards_GymId] ON [gamification].[member_leaderboards] ([GymId]);
GO


CREATE INDEX [IX_testimonials_ProfileId] ON [gamification].[testimonials] ([ProfileId]);
GO


CREATE UNIQUE INDEX [IX_trainer_monthly_scores_GymId_TrainerId_Month_Year] ON [gamification].[trainer_monthly_scores] ([GymId], [TrainerId], [Month], [Year]);
GO


CREATE UNIQUE INDEX [IX_trainer_public_profiles_TrainerId_GymId] ON [gamification].[trainer_public_profiles] ([TrainerId], [GymId]);
GO


CREATE INDEX [IX_trainer_ratings_SessionId] ON [gamification].[trainer_ratings] ([SessionId]);
GO


CREATE INDEX [IX_trainer_ratings_TrainerId_GymId] ON [gamification].[trainer_ratings] ([TrainerId], [GymId]);
GO
