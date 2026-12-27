IF SCHEMA_ID(N'feature_flags') IS NULL EXEC(N'CREATE SCHEMA [feature_flags];');
GO


CREATE TABLE [feature_flags].[audit_log] (
    [Id] uniqueidentifier NOT NULL,
    [OccurredAtUtc] datetime2 NOT NULL,
    [ActorUserId] uniqueidentifier NOT NULL,
    [ActorEmail] nvarchar(256) NULL,
    [GymId] uniqueidentifier NULL,
    [ChangeType] nvarchar(50) NOT NULL,
    [FeatureKey] nvarchar(100) NULL,
    [PresetCode] nvarchar(50) NULL,
    [OldValue] nvarchar(100) NULL,
    [NewValue] nvarchar(100) NULL,
    [Reason] nvarchar(500) NULL,
    CONSTRAINT [PK_audit_log] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [feature_flags].[features] (
    [Key] nvarchar(100) NOT NULL,
    [Module] nvarchar(50) NOT NULL,
    [Kind] nvarchar(20) NOT NULL,
    [NameEn] nvarchar(200) NOT NULL,
    [NameAr] nvarchar(200) NOT NULL,
    [DescriptionEn] nvarchar(1000) NOT NULL,
    [DescriptionAr] nvarchar(1000) NOT NULL,
    [Apps] nvarchar(200) NOT NULL,
    [SortOrder] int NOT NULL,
    [IsActive] bit NOT NULL,
    [UpdatedAtUtc] datetime2 NOT NULL,
    CONSTRAINT [PK_features] PRIMARY KEY ([Key])
);
GO


CREATE TABLE [feature_flags].[gym_overrides] (
    [GymId] uniqueidentifier NOT NULL,
    [FeatureKey] nvarchar(100) NOT NULL,
    [Enabled] bit NOT NULL,
    [Reason] nvarchar(500) NULL,
    [SetBy] uniqueidentifier NOT NULL,
    [SetAtUtc] datetime2 NOT NULL,
    CONSTRAINT [PK_gym_overrides] PRIMARY KEY ([GymId], [FeatureKey])
);
GO


CREATE TABLE [feature_flags].[gym_presets] (
    [GymId] uniqueidentifier NOT NULL,
    [PresetCode] nvarchar(50) NOT NULL,
    [UpdatedAtUtc] datetime2 NOT NULL,
    [UpdatedBy] uniqueidentifier NOT NULL,
    CONSTRAINT [PK_gym_presets] PRIMARY KEY ([GymId])
);
GO


CREATE TABLE [feature_flags].[preset_features] (
    [PresetCode] nvarchar(50) NOT NULL,
    [FeatureKey] nvarchar(100) NOT NULL,
    [Enabled] bit NOT NULL,
    CONSTRAINT [PK_preset_features] PRIMARY KEY ([PresetCode], [FeatureKey])
);
GO


CREATE TABLE [feature_flags].[presets] (
    [Code] nvarchar(50) NOT NULL,
    [NameEn] nvarchar(200) NOT NULL,
    [NameAr] nvarchar(200) NOT NULL,
    [LimitsPlanCode] nvarchar(50) NULL,
    [CreatedAtUtc] datetime2 NOT NULL,
    CONSTRAINT [PK_presets] PRIMARY KEY ([Code])
);
GO


CREATE INDEX [IX_audit_log_FeatureKey_OccurredAtUtc] ON [feature_flags].[audit_log] ([FeatureKey], [OccurredAtUtc]);
GO


CREATE INDEX [IX_audit_log_GymId_OccurredAtUtc] ON [feature_flags].[audit_log] ([GymId], [OccurredAtUtc]);
GO


CREATE INDEX [IX_audit_log_OccurredAtUtc] ON [feature_flags].[audit_log] ([OccurredAtUtc]);
GO


CREATE INDEX [IX_gym_presets_PresetCode] ON [feature_flags].[gym_presets] ([PresetCode]);
GO
