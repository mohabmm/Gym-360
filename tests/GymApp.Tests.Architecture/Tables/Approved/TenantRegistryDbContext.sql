IF SCHEMA_ID(N'gyms_registry') IS NULL EXEC(N'CREATE SCHEMA [gyms_registry];');
GO


CREATE TABLE [gyms_registry].[gyms] (
    [GymId] uniqueidentifier NOT NULL,
    [OwnerId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [Slug] nvarchar(100) NOT NULL,
    [SchemaPrefix] nvarchar(20) NOT NULL,
    [SequentialNumber] int NOT NULL IDENTITY,
    [Status] nvarchar(20) NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [GymCode] nvarchar(6) NULL,
    CONSTRAINT [PK_gyms] PRIMARY KEY ([GymId])
);
GO


CREATE UNIQUE INDEX [IX_gyms_GymCode] ON [gyms_registry].[gyms] ([GymCode]) WHERE [GymCode] IS NOT NULL;
GO


CREATE INDEX [IX_gyms_OwnerId] ON [gyms_registry].[gyms] ([OwnerId]);
GO


CREATE UNIQUE INDEX [IX_gyms_SchemaPrefix] ON [gyms_registry].[gyms] ([SchemaPrefix]);
GO


CREATE UNIQUE INDEX [IX_gyms_SequentialNumber] ON [gyms_registry].[gyms] ([SequentialNumber]);
GO


CREATE UNIQUE INDEX [IX_gyms_Slug] ON [gyms_registry].[gyms] ([Slug]);
GO
