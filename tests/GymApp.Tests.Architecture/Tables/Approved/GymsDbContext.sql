IF SCHEMA_ID(N'gyms') IS NULL EXEC(N'CREATE SCHEMA [gyms];');
GO


CREATE TABLE [gyms].[announcements] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Title] nvarchar(300) NOT NULL,
    [Content] nvarchar(max) NOT NULL,
    [ImageUrl] nvarchar(1000) NULL,
    [Category] nvarchar(50) NOT NULL,
    [TargetAudience] nvarchar(50) NOT NULL,
    [PublishedAt] datetime2 NULL,
    [ScheduledAt] datetime2 NULL,
    [NotifiedAt] datetime2 NULL,
    [CreatedBy] uniqueidentifier NOT NULL,
    CONSTRAINT [PK_announcements] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[check_ins] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [Method] nvarchar(50) NOT NULL,
    [CheckedInAt] datetime2 NOT NULL,
    [StaffId] uniqueidentifier NULL,
    CONSTRAINT [PK_check_ins] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[classes] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [Description] nvarchar(2000) NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [Schedule_DayOfWeek] nvarchar(20) NOT NULL,
    [Schedule_StartTime] time NOT NULL,
    [Schedule_DurationMinutes] int NOT NULL,
    [Schedule_IsRecurring] bit NOT NULL,
    [Capacity] int NOT NULL,
    [WaitlistEnabled] bit NOT NULL,
    [Status] nvarchar(50) NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_classes] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[data_import_jobs] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [UploadedByUserId] uniqueidentifier NOT NULL,
    [Source] int NOT NULL,
    [Status] int NOT NULL,
    [OriginalFileName] nvarchar(260) NOT NULL,
    [StoragePath] nvarchar(500) NOT NULL,
    [FileSizeBytes] bigint NOT NULL,
    [TotalRowCount] int NOT NULL,
    [SuccessCount] int NOT NULL,
    [FailureCount] int NOT NULL,
    [ErrorReportPath] nvarchar(500) NULL,
    [FailureReason] nvarchar(1000) NULL,
    [CreatedAt] datetime2 NOT NULL,
    [StartedAt] datetime2 NULL,
    [CompletedAt] datetime2 NULL,
    CONSTRAINT [PK_data_import_jobs] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[gym_members] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [MemberNumber] nvarchar(40) NOT NULL,
    [Section] nvarchar(60) NULL,
    [JoinedAt] datetime2 NOT NULL,
    [IsFrozen] bit NOT NULL DEFAULT CAST(0 AS bit),
    [FrozenAt] datetime2 NULL,
    CONSTRAINT [PK_gym_members] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[gym_seasonal_hours] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [StartDate] date NOT NULL,
    [EndDate] date NOT NULL,
    [IsActive] bit NOT NULL,
    CONSTRAINT [PK_gym_seasonal_hours] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[gym_sections] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [SectionType] nvarchar(50) NOT NULL,
    [Name] nvarchar(200) NULL,
    [IsActive] bit NOT NULL,
    CONSTRAINT [PK_gym_sections] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[gym_session_policies] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [CancellationWindowHours] int NOT NULL,
    [NoshowThreshold] int NOT NULL,
    [NoshowWindowDays] int NOT NULL,
    [NoshowAction] nvarchar(50) NOT NULL,
    [UpdatedAt] datetime2 NULL,
    [UpdatedBy] uniqueidentifier NULL,
    CONSTRAINT [PK_gym_session_policies] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[gym_trainer_requests] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [Status] nvarchar(20) NOT NULL,
    [RequestedAt] datetime2 NOT NULL,
    [DecidedAt] datetime2 NULL,
    [Bio] nvarchar(2000) NULL,
    [Specializations] nvarchar(max) NOT NULL,
    CONSTRAINT [PK_gym_trainer_requests] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[gyms] (
    [Id] uniqueidentifier NOT NULL,
    [OwnerId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [Description] nvarchar(2000) NULL,
    [Address_Street] nvarchar(500) NOT NULL,
    [Address_City] nvarchar(100) NOT NULL,
    [Address_State] nvarchar(100) NOT NULL,
    [Address_Country] nvarchar(100) NOT NULL,
    [Address_ZipCode] nvarchar(20) NOT NULL,
    [Address_Latitude] float NULL,
    [Address_Longitude] float NULL,
    [Contact_Email] nvarchar(256) NOT NULL,
    [Contact_Phone] nvarchar(50) NOT NULL,
    [Contact_Website] nvarchar(500) NULL,
    [Branding_LogoUrl] nvarchar(1000) NULL,
    [Branding_PrimaryColor] nvarchar(7) NULL,
    [Branding_SecondaryColor] nvarchar(7) NULL,
    [Branding_CoverPhotoUrl] nvarchar(1000) NULL,
    [GymCode] nvarchar(6) NOT NULL,
    [Status] nvarchar(50) NOT NULL,
    [PaymentStatus] nvarchar(50) NOT NULL,
    [Social_Facebook] nvarchar(500) NULL,
    [Social_Instagram] nvarchar(500) NULL,
    [Social_Twitter] nvarchar(500) NULL,
    [Social_Website] nvarchar(500) NULL,
    [SuspendedAt] datetime2 NULL,
    [SuspensionReason] nvarchar(1000) NULL,
    [GracePeriodEndsAt] datetime2 NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    [KioskPinHash] nvarchar(120) NULL,
    [Amenities] nvarchar(max) NOT NULL,
    [MemberIds] nvarchar(max) NOT NULL,
    [TrainerIds] nvarchar(max) NOT NULL,
    CONSTRAINT [PK_gyms] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[member_notes] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [CreatedBy] uniqueidentifier NOT NULL,
    [Content] nvarchar(2000) NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_member_notes] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[member_onboardings] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [MedicalHistory] nvarchar(2000) NULL,
    [FitnessGoals] nvarchar(2000) NULL,
    [Injuries] nvarchar(2000) NULL,
    [Medications] nvarchar(2000) NULL,
    [FitnessLevel] nvarchar(50) NULL,
    CONSTRAINT [PK_member_onboardings] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[staff_role_permissions] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [StaffRole] nvarchar(50) NOT NULL,
    [PermissionCode] nvarchar(100) NOT NULL,
    [IsAllowed] bit NOT NULL,
    CONSTRAINT [PK_staff_role_permissions] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[staff_roles] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [Role] nvarchar(50) NOT NULL,
    CONSTRAINT [PK_staff_roles] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[trainer_rates] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [RatePerSession] decimal(10,2) NOT NULL,
    [Currency] nvarchar(3) NOT NULL DEFAULT N'EGP',
    [EffectiveFrom] datetime2 NOT NULL,
    [SetBy] uniqueidentifier NOT NULL,
    CONSTRAINT [PK_trainer_rates] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [gyms].[class_bookings] (
    [Id] uniqueidentifier NOT NULL,
    [GymClassId] uniqueidentifier NOT NULL,
    [MemberId] uniqueidentifier NOT NULL,
    [Status] nvarchar(50) NOT NULL,
    [BookedAt] datetime2 NOT NULL,
    [CancelledAt] datetime2 NULL,
    CONSTRAINT [PK_class_bookings] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_class_bookings_classes_GymClassId] FOREIGN KEY ([GymClassId]) REFERENCES [gyms].[classes] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [gyms].[gym_seasonal_day_schedules] (
    [GymSeasonalHoursId] uniqueidentifier NOT NULL,
    [Id] int NOT NULL IDENTITY,
    [DayOfWeek] nvarchar(20) NOT NULL,
    [OpenTime] time NOT NULL,
    [CloseTime] time NOT NULL,
    [IsClosed] bit NOT NULL,
    CONSTRAINT [PK_gym_seasonal_day_schedules] PRIMARY KEY ([GymSeasonalHoursId], [Id]),
    CONSTRAINT [FK_gym_seasonal_day_schedules_gym_seasonal_hours_GymSeasonalHoursId] FOREIGN KEY ([GymSeasonalHoursId]) REFERENCES [gyms].[gym_seasonal_hours] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [gyms].[gym_operating_hours] (
    [GymId] uniqueidentifier NOT NULL,
    [Id] int NOT NULL IDENTITY,
    [DayOfWeek] nvarchar(20) NOT NULL,
    [OpenTime] time NOT NULL,
    [CloseTime] time NOT NULL,
    [IsClosed] bit NOT NULL,
    CONSTRAINT [PK_gym_operating_hours] PRIMARY KEY ([GymId], [Id]),
    CONSTRAINT [FK_gym_operating_hours_gyms_GymId] FOREIGN KEY ([GymId]) REFERENCES [gyms].[gyms] ([Id]) ON DELETE CASCADE
);
GO


CREATE INDEX [IX_announcements_GymId] ON [gyms].[announcements] ([GymId]);
GO


CREATE INDEX [IX_check_ins_GymId_MemberId_CheckedInAt] ON [gyms].[check_ins] ([GymId], [MemberId], [CheckedInAt]);
GO


CREATE INDEX [IX_class_bookings_GymClassId] ON [gyms].[class_bookings] ([GymClassId]);
GO


CREATE INDEX [IX_class_bookings_MemberId] ON [gyms].[class_bookings] ([MemberId]);
GO


CREATE INDEX [IX_classes_GymId] ON [gyms].[classes] ([GymId]);
GO


CREATE INDEX [IX_classes_TrainerId] ON [gyms].[classes] ([TrainerId]);
GO


CREATE INDEX [IX_data_import_jobs_GymId_CreatedAt] ON [gyms].[data_import_jobs] ([GymId], [CreatedAt]);
GO


CREATE INDEX [IX_data_import_jobs_Status] ON [gyms].[data_import_jobs] ([Status]);
GO


CREATE UNIQUE INDEX [IX_gym_members_GymId_MemberId] ON [gyms].[gym_members] ([GymId], [MemberId]);
GO


CREATE UNIQUE INDEX [IX_gym_members_GymId_MemberNumber] ON [gyms].[gym_members] ([GymId], [MemberNumber]);
GO


CREATE INDEX [IX_gym_seasonal_hours_GymId] ON [gyms].[gym_seasonal_hours] ([GymId]);
GO


CREATE INDEX [IX_gym_sections_GymId] ON [gyms].[gym_sections] ([GymId]);
GO


CREATE UNIQUE INDEX [IX_gym_session_policies_GymId] ON [gyms].[gym_session_policies] ([GymId]);
GO


CREATE INDEX [IX_gym_trainer_requests_GymId_Status] ON [gyms].[gym_trainer_requests] ([GymId], [Status]);
GO


CREATE UNIQUE INDEX [IX_gym_trainer_requests_GymId_TrainerId] ON [gyms].[gym_trainer_requests] ([GymId], [TrainerId]);
GO


CREATE UNIQUE INDEX [IX_gyms_GymCode] ON [gyms].[gyms] ([GymCode]);
GO


CREATE INDEX [IX_gyms_OwnerId] ON [gyms].[gyms] ([OwnerId]);
GO


CREATE INDEX [IX_member_notes_GymId_MemberId] ON [gyms].[member_notes] ([GymId], [MemberId]);
GO


CREATE UNIQUE INDEX [IX_member_onboardings_GymId_MemberId] ON [gyms].[member_onboardings] ([GymId], [MemberId]);
GO


CREATE UNIQUE INDEX [IX_staff_role_permissions_GymId_StaffRole_PermissionCode] ON [gyms].[staff_role_permissions] ([GymId], [StaffRole], [PermissionCode]);
GO


CREATE UNIQUE INDEX [IX_staff_roles_GymId_UserId] ON [gyms].[staff_roles] ([GymId], [UserId]);
GO


CREATE UNIQUE INDEX [IX_trainer_rates_GymId_TrainerId] ON [gyms].[trainer_rates] ([GymId], [TrainerId]);
GO
