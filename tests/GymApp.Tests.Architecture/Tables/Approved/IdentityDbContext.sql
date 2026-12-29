IF SCHEMA_ID(N'identity') IS NULL EXEC(N'CREATE SCHEMA [identity];');
GO


CREATE TABLE [identity].[otp_codes] (
    [Id] uniqueidentifier NOT NULL,
    [user_id] uniqueidentifier NOT NULL,
    [code] nvarchar(10) NOT NULL,
    [purpose] nvarchar(30) NOT NULL,
    [expires_at] datetime2 NOT NULL,
    [is_used] bit NOT NULL,
    [created_at] datetime2 NOT NULL,
    [wrong_tries] int NOT NULL DEFAULT 0,
    CONSTRAINT [PK_otp_codes] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [identity].[outbox_message_consumers] (
    [OutboxMessageId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    CONSTRAINT [PK_outbox_message_consumers] PRIMARY KEY ([OutboxMessageId], [Name])
);
GO


CREATE TABLE [identity].[outbox_messages] (
    [Id] uniqueidentifier NOT NULL,
    [OccurredOnUtc] datetime2 NOT NULL,
    [Type] nvarchar(max) NOT NULL,
    [Content] nvarchar(max) NOT NULL,
    [ProcessedOnUtc] datetime2 NULL,
    [Error] nvarchar(max) NULL,
    [RetryCount] int NOT NULL,
    CONSTRAINT [PK_outbox_messages] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [identity].[owners] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [CompanyName] nvarchar(200) NOT NULL,
    [BillingEmail] nvarchar(256) NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_owners] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [identity].[platform_admins] (
    [Id] uniqueidentifier NOT NULL,
    [user_id] uniqueidentifier NOT NULL,
    [admin_role] nvarchar(20) NOT NULL,
    [created_by] uniqueidentifier NULL,
    [created_at] datetime2 NOT NULL,
    CONSTRAINT [PK_platform_admins] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [identity].[platform_settings] (
    [Id] uniqueidentifier NOT NULL,
    [Key] nvarchar(128) NOT NULL,
    [Value] nvarchar(4000) NULL,
    [UpdatedAt] datetime2 NOT NULL,
    [UpdatedBy] uniqueidentifier NULL,
    CONSTRAINT [PK_platform_settings] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [identity].[user_consents] (
    [Id] uniqueidentifier NOT NULL,
    [user_id] uniqueidentifier NOT NULL,
    [consent_type] nvarchar(100) NOT NULL,
    [is_granted] bit NOT NULL,
    [granted_at] datetime2 NOT NULL,
    [withdrawn_at] datetime2 NULL,
    [consent_text] nvarchar(2000) NOT NULL,
    [ip_address] nvarchar(50) NOT NULL,
    CONSTRAINT [PK_user_consents] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [identity].[users] (
    [Id] uniqueidentifier NOT NULL,
    [email] nvarchar(256) NOT NULL,
    [phone_number] nvarchar(20) NOT NULL,
    [password_hash] nvarchar(512) NOT NULL,
    [on_first_password] bit NOT NULL DEFAULT CAST(0 AS bit),
    [first_name] nvarchar(100) NOT NULL,
    [last_name] nvarchar(100) NOT NULL,
    [profile_photo_url] nvarchar(500) NULL,
    [date_of_birth] datetime2 NULL,
    [gender] nvarchar(10) NOT NULL,
    [national_id] nvarchar(20) NULL,
    [role] nvarchar(20) NOT NULL,
    [status] nvarchar(30) NOT NULL,
    [language] nvarchar(10) NOT NULL,
    [created_at] datetime2 NOT NULL,
    [updated_at] datetime2 NOT NULL,
    [last_login_at] datetime2 NULL,
    [owner_id] uniqueidentifier NULL,
    CONSTRAINT [PK_users] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [identity].[contracts] (
    [Id] uniqueidentifier NOT NULL,
    [OwnerId] uniqueidentifier NOT NULL,
    [DashboardMode] nvarchar(20) NOT NULL,
    [PlanTier] nvarchar(50) NOT NULL,
    [EffectiveFrom] datetime2 NOT NULL,
    [EffectiveTo] datetime2 NULL,
    CONSTRAINT [PK_contracts] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_contracts_owners_OwnerId] FOREIGN KEY ([OwnerId]) REFERENCES [identity].[owners] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [identity].[refresh_tokens] (
    [Id] uniqueidentifier NOT NULL,
    [token] nvarchar(500) NOT NULL,
    [expires_at] datetime2 NOT NULL,
    [created_at] datetime2 NOT NULL,
    [revoked_at] datetime2 NULL,
    [selected_gym_id] uniqueidentifier NULL,
    [user_id] uniqueidentifier NOT NULL,
    CONSTRAINT [PK_refresh_tokens] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_refresh_tokens_users_user_id] FOREIGN KEY ([user_id]) REFERENCES [identity].[users] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [identity].[user_gym_memberships] (
    [Id] int NOT NULL IDENTITY,
    [gym_id] uniqueidentifier NOT NULL,
    [role] nvarchar(20) NOT NULL,
    [joined_at] datetime2 NOT NULL,
    [is_active] bit NOT NULL,
    [section] nvarchar(50) NULL,
    [member_number] nvarchar(50) NULL,
    [UserId] uniqueidentifier NOT NULL,
    CONSTRAINT [PK_user_gym_memberships] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_user_gym_memberships_users_UserId] FOREIGN KEY ([UserId]) REFERENCES [identity].[users] ([Id]) ON DELETE CASCADE
);
GO


CREATE UNIQUE INDEX [IX_contracts_OwnerId] ON [identity].[contracts] ([OwnerId]);
GO


CREATE INDEX [IX_otp_codes_user_id_purpose] ON [identity].[otp_codes] ([user_id], [purpose]);
GO


CREATE UNIQUE INDEX [IX_owners_UserId] ON [identity].[owners] ([UserId]);
GO


CREATE UNIQUE INDEX [IX_platform_admins_user_id] ON [identity].[platform_admins] ([user_id]);
GO


CREATE UNIQUE INDEX [IX_platform_settings_Key] ON [identity].[platform_settings] ([Key]);
GO


CREATE UNIQUE INDEX [IX_refresh_tokens_token] ON [identity].[refresh_tokens] ([token]);
GO


CREATE INDEX [IX_refresh_tokens_user_id] ON [identity].[refresh_tokens] ([user_id]);
GO


CREATE INDEX [IX_user_consents_user_id_consent_type] ON [identity].[user_consents] ([user_id], [consent_type]);
GO


CREATE INDEX [IX_user_gym_memberships_UserId_gym_id_role] ON [identity].[user_gym_memberships] ([UserId], [gym_id], [role]);
GO


CREATE UNIQUE INDEX [UX_user_gym_memberships_active_per_user] ON [identity].[user_gym_memberships] ([UserId]) WHERE [is_active] = 1;
GO


CREATE UNIQUE INDEX [IX_users_email] ON [identity].[users] ([email]);
GO


CREATE INDEX [IX_users_owner_id] ON [identity].[users] ([owner_id]);
GO
