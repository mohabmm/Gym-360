IF SCHEMA_ID(N'communication') IS NULL EXEC(N'CREATE SCHEMA [communication];');
GO


CREATE TABLE [communication].[conversations] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Type] nvarchar(20) NOT NULL,
    [participant_ids] nvarchar(max) NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    [LastMessageAt] datetime2 NULL,
    CONSTRAINT [PK_conversations] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [communication].[notification_preferences] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NULL,
    [preferences] nvarchar(max) NOT NULL,
    [QuietHoursStart] time NULL,
    [QuietHoursEnd] time NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_notification_preferences] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [communication].[notifications] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NULL,
    [Title] nvarchar(200) NOT NULL,
    [Body] nvarchar(2000) NOT NULL,
    [Type] nvarchar(50) NOT NULL,
    [data] nvarchar(max) NOT NULL,
    [IsRead] bit NOT NULL,
    [ReadAt] datetime2 NULL,
    [IsPushSent] bit NOT NULL,
    [PushSentAt] datetime2 NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_notifications] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [communication].[user_device_tokens] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [Token] nvarchar(512) NOT NULL,
    [Platform] nvarchar(20) NOT NULL,
    [RegisteredAtUtc] datetime2 NOT NULL,
    [LastSeenUtc] datetime2 NOT NULL,
    CONSTRAINT [PK_user_device_tokens] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [communication].[messages] (
    [Id] uniqueidentifier NOT NULL,
    [ConversationId] uniqueidentifier NOT NULL,
    [SenderId] uniqueidentifier NOT NULL,
    [Content] nvarchar(4000) NOT NULL,
    [MediaUrl] nvarchar(500) NULL,
    [MediaType] nvarchar(20) NOT NULL,
    [IsRead] bit NOT NULL,
    [ReadAt] datetime2 NULL,
    [SentAt] datetime2 NOT NULL,
    CONSTRAINT [PK_messages] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_messages_conversations_ConversationId] FOREIGN KEY ([ConversationId]) REFERENCES [communication].[conversations] ([Id]) ON DELETE CASCADE
);
GO


CREATE INDEX [IX_conversations_GymId] ON [communication].[conversations] ([GymId]);
GO


CREATE INDEX [IX_messages_ConversationId] ON [communication].[messages] ([ConversationId]);
GO


CREATE INDEX [IX_messages_SenderId] ON [communication].[messages] ([SenderId]);
GO


CREATE UNIQUE INDEX [IX_notification_preferences_UserId_GymId] ON [communication].[notification_preferences] ([UserId], [GymId]) WHERE [GymId] IS NOT NULL;
GO


CREATE INDEX [IX_notifications_GymId] ON [communication].[notifications] ([GymId]);
GO


CREATE INDEX [IX_notifications_UserId_IsRead] ON [communication].[notifications] ([UserId], [IsRead]);
GO


CREATE UNIQUE INDEX [IX_user_device_tokens_Token] ON [communication].[user_device_tokens] ([Token]);
GO


CREATE INDEX [IX_user_device_tokens_UserId] ON [communication].[user_device_tokens] ([UserId]);
GO
