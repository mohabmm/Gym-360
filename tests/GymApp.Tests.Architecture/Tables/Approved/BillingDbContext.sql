IF SCHEMA_ID(N'billing') IS NULL EXEC(N'CREATE SCHEMA [billing];');
GO


CREATE TABLE [billing].[features] (
    [Id] uniqueidentifier NOT NULL,
    [Code] nvarchar(50) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [Description] nvarchar(500) NULL,
    [Category] nvarchar(50) NULL,
    [IsActive] bit NOT NULL,
    [SortOrder] int NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_features] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[gym_feature_overrides] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [FeatureId] uniqueidentifier NOT NULL,
    [OverrideValue] bit NOT NULL,
    [Reason] nvarchar(500) NULL,
    [SetBy] uniqueidentifier NOT NULL,
    [SetAt] datetime2 NOT NULL,
    CONSTRAINT [PK_gym_feature_overrides] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[gym_storage_usage] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [ResourceType] nvarchar(50) NOT NULL,
    [CurrentUsage] bigint NOT NULL,
    [LastCalculatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_gym_storage_usage] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[gym_subscriptions] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [PlanId] uniqueidentifier NOT NULL,
    [StartedAt] datetime2 NOT NULL,
    [ExpiresAt] datetime2 NULL,
    [IsActive] bit NOT NULL,
    [IsTrial] bit NOT NULL,
    [TrialExpiresAt] datetime2 NULL,
    [PaymentStatus] nvarchar(20) NOT NULL,
    [LastPaymentAt] datetime2 NULL,
    [NextPaymentDue] datetime2 NULL,
    [OverdueSince] datetime2 NULL,
    [GracePeriodEndsAt] datetime2 NULL,
    CONSTRAINT [PK_gym_subscriptions] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[membership_plans] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [DurationDays] int NOT NULL,
    [price_amount] decimal(10,2) NOT NULL,
    [price_currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [features] nvarchar(max) NOT NULL,
    [IsActive] bit NOT NULL,
    [SortOrder] int NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_membership_plans] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[package_interests] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [SourcePackageId] uniqueidentifier NOT NULL,
    [Source] nvarchar(20) NOT NULL,
    [RecommendedSessions] int NULL,
    [RequestedTemplateId] uniqueidentifier NULL,
    [RequestedSessions] int NULL,
    [RequestedPackageName] nvarchar(100) NULL,
    [Status] nvarchar(20) NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [DismissedAt] datetime2 NULL,
    [DismissedBy] uniqueidentifier NULL,
    CONSTRAINT [PK_package_interests] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[payments] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [amount] decimal(10,2) NOT NULL,
    [currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [PaymentMethod] nvarchar(20) NOT NULL,
    [Purpose] nvarchar(30) NOT NULL,
    [ReferenceId] uniqueidentifier NULL,
    [Status] nvarchar(20) NOT NULL,
    [ReceiptNumber] nvarchar(50) NOT NULL,
    [RecordedBy] uniqueidentifier NOT NULL,
    [VoidReason] nvarchar(500) NULL,
    [VoidedAt] datetime2 NULL,
    [VoidedBy] uniqueidentifier NULL,
    [PaidAt] datetime2 NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_payments] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[plan_change_log] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NULL,
    [ChangeType] nvarchar(30) NOT NULL,
    [EntityType] nvarchar(20) NULL,
    [EntityId] uniqueidentifier NULL,
    [OldValue] nvarchar(500) NULL,
    [NewValue] nvarchar(500) NULL,
    [Reason] nvarchar(500) NULL,
    [ChangedBy] uniqueidentifier NOT NULL,
    [ChangedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_plan_change_log] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[plan_features] (
    [Id] uniqueidentifier NOT NULL,
    [PlanId] uniqueidentifier NOT NULL,
    [FeatureId] uniqueidentifier NOT NULL,
    [IsEnabled] bit NOT NULL,
    [LimitValue] int NULL,
    CONSTRAINT [PK_plan_features] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[plan_storage_limits] (
    [Id] uniqueidentifier NOT NULL,
    [PlanId] uniqueidentifier NOT NULL,
    [ResourceType] nvarchar(50) NOT NULL,
    [LimitValue] bigint NOT NULL,
    CONSTRAINT [PK_plan_storage_limits] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[session_package_templates] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [SessionCount] int NOT NULL,
    [price_per_session_amount] decimal(10,2) NOT NULL,
    [price_per_session_currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [total_price_amount] decimal(10,2) NOT NULL,
    [total_price_currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [ValidityDays] int NULL,
    [IsActive] bit NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_session_package_templates] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[session_packages] (
    [Id] uniqueidentifier NOT NULL,
    [CancelledSessions] int NOT NULL DEFAULT 0,
    [CancelledAt] datetime2 NULL,
    [CancelledBy] uniqueidentifier NULL,
    [CancelReason] nvarchar(500) NULL,
    [PriceBefore] decimal(10,2) NULL,
    [PriceCorrectedAt] datetime2 NULL,
    [PriceCorrectedBy] uniqueidentifier NULL,
    [PriceCorrectionReason] nvarchar(500) NULL,
    [MoneyChanges] int NOT NULL DEFAULT 0,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [TemplateId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [TotalSessions] int NOT NULL,
    [RemainingSessions] int NOT NULL,
    [price_per_session_amount] decimal(10,2) NOT NULL,
    [price_per_session_currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [total_price_amount] decimal(10,2) NOT NULL,
    [total_price_currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [Status] nvarchar(20) NOT NULL,
    [ExpiresAt] datetime2 NULL,
    [AssignedBy] uniqueidentifier NOT NULL,
    [NotPaidYet] bit NOT NULL DEFAULT CAST(0 AS bit),
    [SoldByTrainerId] uniqueidentifier NULL,
    [CreatedAt] datetime2 NOT NULL,
    [IsTrial] bit NOT NULL DEFAULT CAST(0 AS bit),
    [ExhaustedAt] datetime2 NULL,
    [MilestonesSent] int NOT NULL DEFAULT 0,
    [RecapNote] nvarchar(500) NULL,
    [RecommendedSessions] int NULL,
    [RecapSentAt] datetime2 NULL,
    CONSTRAINT [PK_session_packages] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[subscription_plans] (
    [Id] uniqueidentifier NOT NULL,
    [Code] nvarchar(50) NOT NULL,
    [Name] nvarchar(100) NOT NULL,
    [Description] nvarchar(500) NULL,
    [MonthlyPriceEgp] decimal(10,2) NOT NULL,
    [AnnualPriceEgp] decimal(10,2) NOT NULL,
    [MemberLimit] int NOT NULL,
    [TrainerLimit] int NOT NULL,
    [StaffLimit] int NOT NULL,
    [IsActive] bit NOT NULL,
    [IsPublic] bit NOT NULL,
    [IsTimeLimited] bit NOT NULL,
    [AvailableFrom] datetime2 NULL,
    [AvailableUntil] datetime2 NULL,
    [SortOrder] int NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NULL,
    CONSTRAINT [PK_subscription_plans] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[trainer_earnings_records] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [SessionId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [RateApplied] decimal(10,2) NOT NULL,
    [Currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [EarnedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_trainer_earnings_records] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [billing].[package_usage] (
    [Id] uniqueidentifier NOT NULL,
    [SessionPackageId] uniqueidentifier NOT NULL,
    [SessionId] uniqueidentifier NOT NULL,
    [UsedAt] datetime2 NOT NULL,
    [UsageType] nvarchar(20) NOT NULL,
    [TrainerId] uniqueidentifier NULL,
    CONSTRAINT [PK_package_usage] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_package_usage_session_packages_SessionPackageId] FOREIGN KEY ([SessionPackageId]) REFERENCES [billing].[session_packages] ([Id]) ON DELETE CASCADE
);
GO


CREATE UNIQUE INDEX [IX_features_Code] ON [billing].[features] ([Code]);
GO


CREATE UNIQUE INDEX [IX_gym_feature_overrides_GymId_FeatureId] ON [billing].[gym_feature_overrides] ([GymId], [FeatureId]);
GO


CREATE UNIQUE INDEX [IX_gym_storage_usage_GymId_ResourceType] ON [billing].[gym_storage_usage] ([GymId], [ResourceType]);
GO


CREATE UNIQUE INDEX [IX_gym_subscriptions_GymId] ON [billing].[gym_subscriptions] ([GymId]);
GO


CREATE INDEX [IX_membership_plans_GymId] ON [billing].[membership_plans] ([GymId]);
GO


CREATE INDEX [IX_package_interests_GymId_MemberId] ON [billing].[package_interests] ([GymId], [MemberId]);
GO


CREATE INDEX [IX_package_usage_SessionPackageId] ON [billing].[package_usage] ([SessionPackageId]);
GO


CREATE INDEX [IX_payments_GymId] ON [billing].[payments] ([GymId]);
GO


CREATE INDEX [IX_payments_MemberId] ON [billing].[payments] ([MemberId]);
GO


CREATE UNIQUE INDEX [IX_payments_ReceiptNumber] ON [billing].[payments] ([ReceiptNumber]);
GO


CREATE INDEX [IX_plan_change_log_ChangedAt] ON [billing].[plan_change_log] ([ChangedAt]);
GO


CREATE INDEX [IX_plan_change_log_GymId] ON [billing].[plan_change_log] ([GymId]);
GO


CREATE UNIQUE INDEX [IX_plan_features_PlanId_FeatureId] ON [billing].[plan_features] ([PlanId], [FeatureId]);
GO


CREATE UNIQUE INDEX [IX_plan_storage_limits_PlanId_ResourceType] ON [billing].[plan_storage_limits] ([PlanId], [ResourceType]);
GO


CREATE INDEX [IX_session_package_templates_GymId] ON [billing].[session_package_templates] ([GymId]);
GO


CREATE INDEX [IX_session_packages_GymId] ON [billing].[session_packages] ([GymId]);
GO


CREATE INDEX [IX_session_packages_MemberId] ON [billing].[session_packages] ([MemberId]);
GO


CREATE INDEX [IX_session_packages_TrainerId] ON [billing].[session_packages] ([TrainerId]);
GO


CREATE UNIQUE INDEX [IX_subscription_plans_Code] ON [billing].[subscription_plans] ([Code]);
GO


CREATE INDEX [IX_trainer_earnings_records_GymId_TrainerId_EarnedAt] ON [billing].[trainer_earnings_records] ([GymId], [TrainerId], [EarnedAt]);
GO
