IF SCHEMA_ID(N'outbox') IS NULL EXEC(N'CREATE SCHEMA [outbox];');
GO


CREATE TABLE [outbox].[outbox_message_consumers] (
    [OutboxMessageId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    CONSTRAINT [PK_outbox_message_consumers] PRIMARY KEY ([OutboxMessageId], [Name])
);
GO


CREATE TABLE [outbox].[outbox_messages] (
    [Id] uniqueidentifier NOT NULL,
    [OccurredOnUtc] datetime2 NOT NULL,
    [Type] nvarchar(500) NOT NULL,
    [Content] nvarchar(max) NOT NULL,
    [ProcessedOnUtc] datetime2 NULL,
    [Error] nvarchar(max) NULL,
    [RetryCount] int NOT NULL DEFAULT 0,
    CONSTRAINT [PK_outbox_messages] PRIMARY KEY ([Id])
);
GO


CREATE INDEX [IX_outbox_messages_ProcessedOnUtc] ON [outbox].[outbox_messages] ([ProcessedOnUtc]) WHERE [ProcessedOnUtc] IS NULL;
GO
