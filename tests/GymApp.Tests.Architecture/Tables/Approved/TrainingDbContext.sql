IF SCHEMA_ID(N'training') IS NULL EXEC(N'CREATE SCHEMA [training];');
GO


CREATE TABLE [training].[challenge_awards] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TraineeId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NULL,
    [PlanId] uniqueidentifier NULL,
    [WindowStart] date NOT NULL,
    [WindowEnd] date NOT NULL,
    [Target] int NOT NULL,
    [CountAtReach] int NOT NULL,
    [ReachedAt] datetime2 NOT NULL,
    [RewardTextAr] nvarchar(300) NOT NULL,
    [RewardTextEn] nvarchar(300) NOT NULL,
    [DeliveredAt] datetime2 NULL,
    [DeliveredBy] uniqueidentifier NULL,
    CONSTRAINT [PK_challenge_awards] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[exercises] (
    [Id] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameAr] nvarchar(200) NULL,
    [Description] nvarchar(2000) NULL,
    [Instructions] nvarchar(4000) NULL,
    [DemoMediaUrl] nvarchar(500) NULL,
    [muscle_groups] nvarchar(500) NOT NULL,
    [Equipment] nvarchar(50) NOT NULL,
    [Category] nvarchar(50) NOT NULL,
    [Scope] nvarchar(50) NOT NULL,
    [GymId] uniqueidentifier NULL,
    [CreatedBy] uniqueidentifier NULL,
    [IsActive] bit NOT NULL DEFAULT CAST(1 AS bit),
    CONSTRAINT [PK_exercises] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[plan_program_unlocks] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [TraineeId] uniqueidentifier NOT NULL,
    [Length] nvarchar(20) NOT NULL DEFAULT N'OneWeek',
    [UnlockedAt] datetime2 NOT NULL,
    [UnlockedBy] uniqueidentifier NOT NULL,
    [LockedAt] datetime2 NULL,
    [LockedBy] uniqueidentifier NULL,
    CONSTRAINT [PK_plan_program_unlocks] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[plan_templates] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Scope] nvarchar(20) NOT NULL,
    [OwnerTrainerId] uniqueidentifier NULL,
    [CreatedBy] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameAr] nvarchar(200) NULL,
    [Goal] nvarchar(30) NOT NULL,
    [GoalText] nvarchar(200) NULL,
    [DurationWeeks] int NOT NULL,
    [DaysPerWeek] int NOT NULL,
    [document] nvarchar(max) NOT NULL,
    [SampleKey] nvarchar(50) NULL,
    [IsArchived] bit NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_plan_templates] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[plan_workout_completions] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [PlanId] uniqueidentifier NOT NULL,
    [TraineeId] uniqueidentifier NOT NULL,
    [ClientId] uniqueidentifier NOT NULL,
    [DayKey] nvarchar(50) NOT NULL,
    [DayTitle] nvarchar(200) NOT NULL,
    [DayTitleAr] nvarchar(200) NULL,
    [Week] int NOT NULL,
    [SequenceIndex] int NOT NULL,
    [PlanVersion] int NOT NULL,
    [CompletedAt] datetime2 NOT NULL,
    [CompletedOn] date NOT NULL,
    [ReceivedAt] datetime2 NOT NULL,
    [Source] nvarchar(20) NOT NULL,
    [SessionId] uniqueidentifier NULL,
    [DurationMinutes] int NULL,
    [Note] nvarchar(500) NULL,
    [sets] nvarchar(max) NOT NULL,
    [IsVoided] bit NOT NULL,
    [VoidedAt] datetime2 NULL,
    CONSTRAINT [PK_plan_workout_completions] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[programs] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameAr] nvarchar(200) NULL,
    [Description] nvarchar(2000) NULL,
    [DurationWeeks] int NOT NULL,
    [IsTemplate] bit NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_programs] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[remote_workout_configs] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [ClientId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [IsActive] bit NOT NULL,
    [ActivatedAt] datetime2 NOT NULL,
    [DeactivatedAt] datetime2 NULL,
    [Reason] nvarchar(500) NULL,
    CONSTRAINT [PK_remote_workout_configs] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[training_plan_settings] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [InactiveDays] int NOT NULL DEFAULT 5,
    [ChallengeTarget] int NOT NULL DEFAULT 12,
    [ChallengeWindowDays] int NOT NULL DEFAULT 30,
    [RewardTextAr] nvarchar(300) NULL,
    [RewardTextEn] nvarchar(300) NULL,
    [UpdatedAt] datetime2 NOT NULL,
    [UpdatedBy] uniqueidentifier NULL,
    CONSTRAINT [PK_training_plan_settings] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[training_plans] (
    [Id] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [TraineeId] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [SourceTemplateId] uniqueidentifier NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameAr] nvarchar(200) NULL,
    [Goal] nvarchar(30) NOT NULL,
    [GoalText] nvarchar(200) NULL,
    [DurationWeeks] int NOT NULL,
    [DaysPerWeek] int NOT NULL,
    [document] nvarchar(max) NOT NULL,
    [StartDate] date NOT NULL,
    [Status] nvarchar(20) NOT NULL,
    [Version] int NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    [EndedAt] datetime2 NULL,
    [Limit] nvarchar(20) NOT NULL DEFAULT N'None',
    [EndsOn] date NULL,
    CONSTRAINT [PK_training_plans] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[workout_assignments] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [ClientId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [WorkoutId] uniqueidentifier NULL,
    [ProgramId] uniqueidentifier NULL,
    [AssignmentType] nvarchar(50) NOT NULL,
    [StartDate] date NOT NULL,
    [EndDate] date NULL,
    [Status] nvarchar(50) NOT NULL,
    [Notes] nvarchar(2000) NULL,
    [IsRemoteMode] bit NOT NULL,
    CONSTRAINT [PK_workout_assignments] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[workout_logs] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [WorkoutId] uniqueidentifier NULL,
    [Date] date NOT NULL,
    [StartedAt] datetime2 NOT NULL,
    [CompletedAt] datetime2 NULL,
    [DurationMinutes] int NULL,
    [Notes] nvarchar(2000) NULL,
    [muscle_groups_worked] nvarchar(500) NOT NULL,
    [PerceivedExertion] int NULL,
    CONSTRAINT [PK_workout_logs] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[workouts] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameAr] nvarchar(200) NULL,
    [Description] nvarchar(2000) NULL,
    [EstimatedDurationMinutes] int NULL,
    [target_muscle_groups] nvarchar(500) NOT NULL,
    [IsTemplate] bit NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_workouts] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [training].[program_weeks] (
    [Id] uniqueidentifier NOT NULL,
    [ProgramId] uniqueidentifier NOT NULL,
    [WeekNumber] int NOT NULL,
    [Theme] nvarchar(200) NULL,
    [day_workouts] nvarchar(max) NOT NULL,
    CONSTRAINT [PK_program_weeks] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_program_weeks_programs_ProgramId] FOREIGN KEY ([ProgramId]) REFERENCES [training].[programs] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [training].[log_sets] (
    [Id] uniqueidentifier NOT NULL,
    [WorkoutLogId] uniqueidentifier NOT NULL,
    [ExerciseId] uniqueidentifier NOT NULL,
    [SetNumber] int NOT NULL,
    [Reps] int NOT NULL,
    [Weight] decimal(10,2) NULL,
    [WeightUnit] nvarchar(10) NOT NULL,
    [DurationSeconds] int NULL,
    [IsCompleted] bit NOT NULL,
    [Notes] nvarchar(500) NULL,
    CONSTRAINT [PK_log_sets] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_log_sets_workout_logs_WorkoutLogId] FOREIGN KEY ([WorkoutLogId]) REFERENCES [training].[workout_logs] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [training].[workout_exercises] (
    [Id] uniqueidentifier NOT NULL,
    [WorkoutId] uniqueidentifier NOT NULL,
    [ExerciseId] uniqueidentifier NOT NULL,
    [Order] int NOT NULL,
    [Sets] int NOT NULL,
    [Reps] nvarchar(50) NOT NULL,
    [Weight] decimal(10,2) NULL,
    [DurationSeconds] int NULL,
    [RestSeconds] int NULL,
    [Notes] nvarchar(500) NULL,
    [SupersetGroupId] uniqueidentifier NULL,
    CONSTRAINT [PK_workout_exercises] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_workout_exercises_workouts_WorkoutId] FOREIGN KEY ([WorkoutId]) REFERENCES [training].[workouts] ([Id]) ON DELETE CASCADE
);
GO


IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Category', N'CreatedBy', N'DemoMediaUrl', N'Description', N'Equipment', N'GymId', N'Instructions', N'IsActive', N'muscle_groups', N'Name', N'NameAr', N'Scope') AND [object_id] = OBJECT_ID(N'[training].[exercises]'))
    SET IDENTITY_INSERT [training].[exercises] ON;
INSERT INTO [training].[exercises] ([Id], [Category], [CreatedBy], [DemoMediaUrl], [Description], [Equipment], [GymId], [Instructions], [IsActive], [muscle_groups], [Name], [NameAr], [Scope])
VALUES ('a1b2c300-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Jumping Jacks', N'القفز مع فتح الذراعين والأرجل', N'Global'),
('a1b2c301-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Sprints', N'العدو السريع', N'Global'),
('a1b2c302-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Outdoor Running', N'الجري في الهواء الطلق', N'Global'),
('a1b2c303-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Outdoor Cycling', N'ركوب الدراجة في الهواء الطلق', N'Global'),
('a1b2c304-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Jump Rope', N'نط الحبل', N'Global'),
('a1b2c305-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Double Unders', N'نط الحبل المزدوج', N'Global'),
('a1b2c306-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Burpees', N'بيربي', N'Global'),
('a1b2c307-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Cardio', N'High Knees', N'رفع الركبتين عالياً', N'Global'),
('a1b2c308-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Hip Flexor Stretch', N'إطالة ثنيات الورك', N'Global'),
('a1b2c309-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Chest Stretch (Doorway)', N'إطالة الصدر (عند الباب)', N'Global'),
('a1b2c30a-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Shoulder Stretch (Cross-Body)', N'إطالة الكتف (عبر الجسم)', N'Global'),
('a1b2c30b-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Tricep Stretch (Overhead)', N'إطالة الترايسبس (فوق الرأس)', N'Global'),
('a1b2c30c-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Swimming', N'السباحة', N'Global'),
('a1b2c30d-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Battle Ropes', N'حبال المعركة', N'Global'),
('a1b2c30e-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Hamstring Stretch', N'إطالة العضلة الخلفية', N'Global'),
('a1b2c30f-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Quad Stretch', N'إطالة العضلة الأمامية', N'Global'),
('a1b2c310-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Hollow Body Hold', N'ثبات الجسم المجوف', N'Global'),
('a1b2c311-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Treadmill Running', N'الجري على المشاية', N'Global'),
('a1b2c312-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Treadmill Walking', N'المشي على المشاية', N'Global'),
('a1b2c313-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Treadmill Incline Walking', N'المشي المائل على المشاية', N'Global'),
('a1b2c314-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Decline Sit-Ups', N'تمرين المعدة على مقعد مائل', N'Global'),
('a1b2c315-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Dragon Flag', N'علم التنين', N'Global'),
('a1b2c316-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Flutter Kicks', N'ركلات الرفرفة', N'Global'),
('a1b2c317-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Toe Touches', N'لمس أصابع القدم', N'Global'),
('a1b2c318-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Stair Climber', N'جهاز صعود السلالم', N'Global'),
('a1b2c319-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'StairMaster', N'ستير ماستر', N'Global'),
('a1b2c31a-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Assault Bike', N'دراجة الهواء', N'Global'),
('a1b2c31b-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Ski Erg', N'جهاز التزلج', N'Global'),
('a1b2c31c-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Stationary Bike', N'الدراجة الثابتة', N'Global'),
('a1b2c31d-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Recumbent Bike', N'الدراجة المستلقية', N'Global'),
('a1b2c31e-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Elliptical Trainer', N'جهاز الأوربتراك', N'Global'),
('a1b2c31f-e5f6-7890-abcd-ef1234567890', N'Cardio', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Cardio', N'Rowing Machine', N'جهاز التجديف', N'Global'),
('a1b2c324-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Medicine Ball Chest Pass', N'تمرير الكرة الطبية من الصدر', N'Global'),
('a1b2c325-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Medicine Ball Rotational Throw', N'رمي الكرة الطبية بالدوران', N'Global'),
('a1b2c326-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Skater Jump', N'قفزة المتزلج', N'Global'),
('a1b2c330-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Seated Forward Fold', N'الانحناء للأمام جالساً', N'Global'),
('a1b2c331-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Standing Calf Stretch', N'إطالة السمانة واقفاً', N'Global'),
('a1b2c332-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Foam Rolling (Full Body)', N'الفوم رولر (الجسم كامل)', N'Global'),
('a1b2c333-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Foam Rolling (IT Band)', N'الفوم رولر (جانب الفخذ)', N'Global'),
('a1b2c334-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Lat Stretch', N'إطالة عضلة الظهر العريضة', N'Global'),
('a1b2c335-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Cat-Cow Stretch', N'إطالة القطة والبقرة', N'Global'),
('a1b2c336-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Child''s Pose', N'وضعية الطفل', N'Global');
INSERT INTO [training].[exercises] ([Id], [Category], [CreatedBy], [DemoMediaUrl], [Description], [Equipment], [GymId], [Instructions], [IsActive], [muscle_groups], [Name], [NameAr], [Scope])
VALUES ('a1b2c337-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'None', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Pigeon Pose', N'وضعية الحمامة', N'Global'),
('a1b2c338-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Tuck Jump', N'القفز مع ضم الركبتين', N'Global'),
('a1b2c339-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Lateral Bound', N'الوثب الجانبي', N'Global'),
('a1b2c33a-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Plyo Push-Up', N'تمرين الضغط الانفجاري', N'Global'),
('a1b2c33b-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Medicine Ball Slam', N'رمي الكرة الطبية على الأرض', N'Global'),
('a1b2c33c-e5f6-7890-abcd-ef1234567890', N'Flexibility', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Foam Rolling (Back)', N'الفوم رولر (الظهر)', N'Global'),
('a1b2c33d-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Box Jump', N'القفز على الصندوق', N'Global'),
('a1b2c33e-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Depth Jump', N'قفزة العمق', N'Global'),
('a1b2c33f-e5f6-7890-abcd-ef1234567890', N'Plyometric', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'FullBody', N'Broad Jump', N'الوثب الطويل', N'Global'),
('a1b2c340-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Nordic Hamstring Curl', N'ثني الخلفية النوردي', N'Global'),
('a1b2c341-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Legs', N'Cable Pull-Through', N'السحب بين الأرجل بالكابل', N'Global'),
('a1b2c342-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Standing Calf Raise (Machine)', N'رفع السمانة واقفاً (جهاز)', N'Global'),
('a1b2c343-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Seated Calf Raise (Machine)', N'رفع السمانة جالساً (جهاز)', N'Global'),
('a1b2c344-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Dumbbell Romanian Deadlift', N'الرفعة الميتة الرومانية بالدمبل', N'Global'),
('a1b2c345-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Single-Leg Romanian Deadlift', N'الرفعة الميتة الرومانية برجل واحدة', N'Global'),
('a1b2c346-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Good Morning', N'تمرين صباح الخير', N'Global'),
('a1b2c347-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Glute-Ham Raise', N'رفع الجلوت والخلفية', N'Global'),
('a1b2c348-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Dumbbell Calf Raise', N'رفع السمانة بالدمبل', N'Global'),
('a1b2c349-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Single-Leg Calf Raise', N'رفع السمانة برجل واحدة', N'Global'),
('a1b2c34a-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Bodyweight Calf Raise', N'رفع السمانة بوزن الجسم', N'Global'),
('a1b2c34b-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Barbell Hip Thrust', N'دفع الورك بالبار', N'Global'),
('a1b2c34c-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Leg Press Calf Raise', N'رفع السمانة على جهاز ضغط الأرجل', N'Global'),
('a1b2c34d-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Smith Machine Calf Raise', N'رفع السمانة على جهاز سميث', N'Global'),
('a1b2c34e-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Donkey Calf Raise', N'رفع السمانة بوضع الانحناء', N'Global'),
('a1b2c34f-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Barbell Calf Raise', N'رفع السمانة بالبار', N'Global'),
('a1b2c350-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'V-Squat Machine', N'جهاز في سكوات', N'Global'),
('a1b2c351-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Pendulum Squat', N'سكوات البندول', N'Global'),
('a1b2c352-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Sissy Squat', N'سيسي سكوات', N'Global'),
('a1b2c353-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Pistol Squat', N'سكوات على رجل واحدة', N'Global'),
('a1b2c354-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Leg Press', N'ضغط الأرجل', N'Global'),
('a1b2c355-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Hack Squat Machine', N'جهاز هاك سكوات', N'Global'),
('a1b2c356-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Leg Extension Machine', N'جهاز تمديد الأرجل', N'Global'),
('a1b2c357-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Smith Machine Squat', N'سكوات على جهاز سميث', N'Global'),
('a1b2c358-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Lying Leg Curl Machine', N'جهاز ثني الأرجل مستلقياً', N'Global'),
('a1b2c359-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Seated Leg Curl Machine', N'جهاز ثني الأرجل جالساً', N'Global'),
('a1b2c35a-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Legs', N'Standing Leg Curl Machine', N'جهاز ثني الأرجل واقفاً', N'Global'),
('a1b2c35b-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Stiff-Leg Deadlift', N'الرفعة الميتة بأرجل مستقيمة', N'Global'),
('a1b2c35c-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Wall Sit', N'الجلوس على الحائط', N'Global'),
('a1b2c35d-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Jump Squat', N'سكوات مع القفز', N'Global'),
('a1b2c35e-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Legs', N'Box Jump', N'القفز على الصندوق', N'Global'),
('a1b2c35f-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Kettlebell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Kettlebell Goblet Squat', N'سكوات الكأس بالكيتل بل', N'Global'),
('a1b2c360-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Leg Raises (Lying)', N'رفع الأرجل (مستلقياً)', N'Global');
INSERT INTO [training].[exercises] ([Id], [Category], [CreatedBy], [DemoMediaUrl], [Description], [Equipment], [GymId], [Instructions], [IsActive], [muscle_groups], [Name], [NameAr], [Scope])
VALUES ('a1b2c361-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Hanging Leg Raises', N'رفع الأرجل معلقاً', N'Global'),
('a1b2c362-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Hanging Knee Raises', N'رفع الركبتين معلقاً', N'Global'),
('a1b2c363-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Russian Twist', N'اللف الروسي', N'Global'),
('a1b2c364-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Bicycle Crunches', N'كرانش الدراجة', N'Global'),
('a1b2c365-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Reverse Crunches', N'الكرانش العكسي', N'Global'),
('a1b2c366-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Sit-Ups', N'تمرين المعدة', N'Global'),
('a1b2c367-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'V-Ups', N'تمرين V للبطن', N'Global'),
('a1b2c368-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Core', N'Cable Crunch', N'كرانش بالكابل', N'Global'),
('a1b2c369-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Core', N'Cable Woodchop', N'تمرين الحطاب بالكابل', N'Global'),
('a1b2c36a-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Core', N'Cable Pallof Press', N'ضغط بالوف بالكابل', N'Global'),
('a1b2c36b-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Core', N'Machine Crunch', N'كرانش على الجهاز', N'Global'),
('a1b2c36c-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Mountain Climbers', N'تسلق الجبل', N'Global'),
('a1b2c36d-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Dead Bug', N'تمرين الحشرة الميتة', N'Global'),
('a1b2c36e-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Bird Dog', N'تمرين الطائر والكلب', N'Global'),
('a1b2c36f-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'Core', N'Ab Wheel Rollout', N'عجلة البطن', N'Global'),
('a1b2c370-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Cable Hip Abduction', N'إبعاد الورك بالكابل', N'Global'),
('a1b2c371-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Machine Hip Thrust', N'دفع الورك على الجهاز', N'Global'),
('a1b2c372-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Machine Hip Abduction', N'جهاز إبعاد الورك', N'Global'),
('a1b2c373-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Machine Hip Adduction', N'جهاز ضم الورك', N'Global'),
('a1b2c374-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Dumbbell Hip Thrust', N'دفع الورك بالدمبل', N'Global'),
('a1b2c375-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Glute Bridge', N'جسر الجلوت', N'Global'),
('a1b2c376-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Single-Leg Glute Bridge', N'جسر الجلوت برجل واحدة', N'Global'),
('a1b2c377-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Cable Kickback', N'الركلة الخلفية بالكابل', N'Global'),
('a1b2c378-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Frog Pump', N'تمرين الضفدع', N'Global'),
('a1b2c379-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Plank', N'البلانك', N'Global'),
('a1b2c37a-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Side Plank', N'البلانك الجانبي', N'Global'),
('a1b2c37b-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Core', N'Crunches', N'تمرين البطن (كرانش)', N'Global'),
('a1b2c37c-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Band', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Banded Clamshell', N'تمرين المحارة بالمطاط', N'Global'),
('a1b2c37d-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Band', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Banded Lateral Walk', N'المشي الجانبي بالمطاط', N'Global'),
('a1b2c37e-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Sumo Squat', N'سكوات سومو', N'Global'),
('a1b2c37f-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Kettlebell', NULL, NULL, CAST(1 AS bit), N'Glutes', N'Kettlebell Sumo Deadlift', N'الرفعة الميتة سومو بالكيتل بل', N'Global'),
('a1b2c380-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Hammer Curl', N'تبادل المطرقة', N'Global'),
('a1b2c381-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Incline Dumbbell Curl', N'تبادل بالدمبل على مقعد مائل', N'Global'),
('a1b2c382-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Concentration Curl', N'تبادل التركيز', N'Global'),
('a1b2c383-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Zottman Curl', N'تبادل زوتمان', N'Global'),
('a1b2c384-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Preacher Curl (Barbell)', N'تبادل على المسند (بار)', N'Global'),
('a1b2c385-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Reverse Barbell Curl', N'تبادل معكوس بالبار', N'Global'),
('a1b2c386-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Drag Curl', N'تبادل السحب', N'Global'),
('a1b2c387-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Dumbbell Curl', N'تبادل بالدمبل', N'Global'),
('a1b2c388-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Biceps', N'High Cable Curl', N'تبادل بالكابل العالي', N'Global'),
('a1b2c389-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Machine Preacher Curl', N'تبادل على جهاز المسند', N'Global'),
('a1b2c38a-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Machine Bicep Curl', N'تبادل البايسبس على الجهاز', N'Global');
INSERT INTO [training].[exercises] ([Id], [Category], [CreatedBy], [DemoMediaUrl], [Description], [Equipment], [GymId], [Instructions], [IsActive], [muscle_groups], [Name], [NameAr], [Scope])
VALUES ('a1b2c38b-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Spider Curl', N'تبادل العنكبوت', N'Global'),
('a1b2c38c-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Cross-Body Hammer Curl', N'تبادل المطرقة عبر الجسم', N'Global'),
('a1b2c38d-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Preacher Curl (Dumbbell)', N'تبادل على المسند (دمبل)', N'Global'),
('a1b2c38e-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Cable Curl', N'تبادل بالكابل', N'Global'),
('a1b2c38f-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Cable Hammer Curl (Rope)', N'تبادل المطرقة بالكابل (حبل)', N'Global'),
('a1b2c390-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Machine Shoulder Press', N'ضغط الأكتاف على الجهاز', N'Global'),
('a1b2c391-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Machine Lateral Raise', N'الرفع الجانبي على الجهاز', N'Global'),
('a1b2c392-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Machine Rear Delt Fly', N'تفتيح الكتف الخلفي على الجهاز', N'Global'),
('a1b2c393-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Smith Machine Shoulder Press', N'ضغط الأكتاف على جهاز سميث', N'Global'),
('a1b2c394-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Cable Lateral Raise', N'الرفع الجانبي بالكابل', N'Global'),
('a1b2c395-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Cable Front Raise', N'الرفع الأمامي بالكابل', N'Global'),
('a1b2c396-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Cable Face Pull', N'سحب الوجه بالكابل', N'Global'),
('a1b2c397-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Cable Rear Delt Fly', N'تفتيح الكتف الخلفي بالكابل', N'Global'),
('a1b2c398-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Band', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Band Pull-Apart', N'شد المطاط للخارج', N'Global'),
('a1b2c399-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Kettlebell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Kettlebell Press', N'ضغط الكيتل بل', N'Global'),
('a1b2c39a-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Barbell Curl', N'تبادل بالبار', N'Global'),
('a1b2c39b-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'EZ-Bar Curl', N'تبادل بالبار المتعرج', N'Global'),
('a1b2c39c-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Landmine Press', N'ضغط لاند ماين', N'Global'),
('a1b2c39d-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Pike Push-Ups', N'تمرين الضغط بوضع القمة', N'Global'),
('a1b2c39e-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Handstand Push-Ups', N'تمرين الضغط بالوقوف على اليدين', N'Global'),
('a1b2c39f-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Other', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Plate Front Raise', N'الرفع الأمامي بالطارة', N'Global'),
('a1b2c3a0-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Barbell Back Squat', N'سكوات خلفي بالبار', N'Global'),
('a1b2c3a1-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Barbell Front Squat', N'سكوات أمامي بالبار', N'Global'),
('a1b2c3a2-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Overhead Squat', N'سكوات فوق الرأس', N'Global'),
('a1b2c3a3-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Zercher Squat', N'سكوات زيرشر', N'Global'),
('a1b2c3a4-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Machine Tricep Extension', N'تمديد الترايسبس على الجهاز', N'Global'),
('a1b2c3a5-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Machine Dip', N'الغطس على الجهاز', N'Global'),
('a1b2c3a6-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'JM Press', N'ضغط جي إم', N'Global'),
('a1b2c3a7-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Kettlebell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Kettlebell Tricep Extension', N'تمديد الترايسبس بالكيتل بل', N'Global'),
('a1b2c3a8-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Dumbbell Walking Lunge', N'الطعن المتحرك بالدمبل', N'Global'),
('a1b2c3a9-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Dumbbell Step-Up', N'الصعود على الصندوق بالدمبل', N'Global'),
('a1b2c3aa-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Dumbbell Bulgarian Split Squat', N'سكوات بلغاري بالدمبل', N'Global'),
('a1b2c3ab-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Goblet Squat', N'سكوات الكأس', N'Global'),
('a1b2c3ac-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Barbell Lunge', N'الطعن بالبار', N'Global'),
('a1b2c3ad-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Barbell Step-Up', N'الصعود على الصندوق بالبار', N'Global'),
('a1b2c3ae-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Dumbbell Squat', N'سكوات بالدمبل', N'Global'),
('a1b2c3af-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Legs', N'Dumbbell Lunge', N'الطعن بالدمبل', N'Global'),
('a1b2c3b0-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Overhead Cable Tricep Extension', N'تمديد الترايسبس فوق الرأس بالكابل', N'Global'),
('a1b2c3b1-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Single-Arm Cable Pushdown', N'ضغط الكابل للأسفل بذراع واحدة', N'Global'),
('a1b2c3b2-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Skull Crusher (EZ-Bar)', N'سكل كراشر (بار متعرج)', N'Global'),
('a1b2c3b3-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Close-Grip Barbell Bench Press', N'ضغط البار بقبضة ضيقة', N'Global'),
('a1b2c3b4-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'21s Curl', N'تبادل 21', N'Global');
INSERT INTO [training].[exercises] ([Id], [Category], [CreatedBy], [DemoMediaUrl], [Description], [Equipment], [GymId], [Instructions], [IsActive], [muscle_groups], [Name], [NameAr], [Scope])
VALUES ('a1b2c3b5-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Kettlebell', NULL, NULL, CAST(1 AS bit), N'Biceps', N'Kettlebell Curl', N'تبادل بالكيتل بل', N'Global'),
('a1b2c3b6-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Tricep Pushdown (Cable)', N'ضغط الترايسبس للأسفل (كابل)', N'Global'),
('a1b2c3b7-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Tricep Rope Pushdown', N'ضغط الترايسبس بالحبل', N'Global'),
('a1b2c3b8-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Tate Press', N'ضغط تيت', N'Global'),
('a1b2c3b9-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Tricep Dips', N'متوازي للترايسبس', N'Global'),
('a1b2c3ba-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Bench Dips', N'الغطس على المقعد', N'Global'),
('a1b2c3bb-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Diamond Push-Ups (Triceps)', N'تمرين الضغط الماسي (ترايسبس)', N'Global'),
('a1b2c3bc-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Barbell Overhead Tricep Extension', N'تمديد الترايسبس فوق الرأس بالبار', N'Global'),
('a1b2c3bd-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Dumbbell Overhead Tricep Extension', N'تمديد الترايسبس فوق الرأس بالدمبل', N'Global'),
('a1b2c3be-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Dumbbell Kickback', N'الركلة الخلفية بالدمبل', N'Global'),
('a1b2c3bf-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Triceps', N'Dumbbell Skull Crusher', N'سكل كراشر بالدمبل', N'Global'),
('a1b2c3c0-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Chest', N'Wide Push-Ups', N'تمرين الضغط الواسع', N'Global'),
('a1b2c3c1-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Chest', N'Diamond Push-Ups', N'تمرين الضغط الماسي', N'Global'),
('a1b2c3c2-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Chest', N'Decline Push-Ups', N'تمرين الضغط المائل للأسفل', N'Global'),
('a1b2c3c3-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Chest', N'Chest Dips', N'متوازي للصدر', N'Global'),
('a1b2c3c4-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Chest', N'Machine Incline Chest Press', N'ضغط الصدر العلوي على الجهاز', N'Global'),
('a1b2c3c5-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Chest', N'Pec Deck Machine', N'جهاز الفراشة', N'Global'),
('a1b2c3c6-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Chest', N'Smith Machine Bench Press', N'ضغط الصدر على جهاز سميث', N'Global'),
('a1b2c3c7-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Chest', N'Push-Ups', N'تمرين الضغط', N'Global'),
('a1b2c3c8-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Bent-Over Barbell Row', N'سحب البار مع الانحناء', N'Global'),
('a1b2c3c9-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Pendlay Row', N'سحب بندلاي', N'Global'),
('a1b2c3ca-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Back', N'T-Bar Row', N'سحب تي بار', N'Global'),
('a1b2c3cb-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Dumbbell Row', N'سحب الدمبل', N'Global'),
('a1b2c3cc-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Svend Press', N'ضغط سفيند', N'Global'),
('a1b2c3cd-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Conventional Deadlift', N'الرفعة الميتة التقليدية', N'Global'),
('a1b2c3ce-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Sumo Deadlift', N'الرفعة الميتة سومو', N'Global'),
('a1b2c3cf-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Romanian Deadlift', N'الرفعة الميتة الرومانية', N'Global'),
('a1b2c3d0-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Close-Grip Bench Press', N'ضغط الصدر بقبضة ضيقة', N'Global'),
('a1b2c3d1-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Dumbbell Bench Press', N'ضغط الصدر بالدمبل', N'Global'),
('a1b2c3d2-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Incline Dumbbell Bench Press', N'ضغط الصدر العلوي بالدمبل', N'Global'),
('a1b2c3d3-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Decline Dumbbell Bench Press', N'ضغط الصدر السفلي بالدمبل', N'Global'),
('a1b2c3d5-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Barbell Bench Press', N'ضغط الصدر بالبار', N'Global'),
('a1b2c3d6-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Incline Barbell Bench Press', N'ضغط الصدر العلوي بالبار', N'Global'),
('a1b2c3d7-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Decline Barbell Bench Press', N'ضغط الصدر السفلي بالبار', N'Global'),
('a1b2c3d8-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Chest', N'Cable Crossover', N'تقاطع الكابل', N'Global'),
('a1b2c3d9-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Chest', N'Low Cable Crossover', N'تقاطع الكابل السفلي', N'Global'),
('a1b2c3da-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Chest', N'Cable Fly', N'تفتيح الصدر بالكابل', N'Global'),
('a1b2c3db-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Chest', N'Machine Chest Press', N'ضغط الصدر على الجهاز', N'Global'),
('a1b2c3dc-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Dumbbell Fly', N'تفتيح الصدر بالدمبل', N'Global'),
('a1b2c3dd-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Incline Dumbbell Fly', N'تفتيح الصدر العلوي بالدمبل', N'Global'),
('a1b2c3de-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Decline Dumbbell Fly', N'تفتيح الصدر السفلي بالدمبل', N'Global'),
('a1b2c3df-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Chest', N'Dumbbell Pullover', N'بول أوفر بالدمبل', N'Global');
INSERT INTO [training].[exercises] ([Id], [Category], [CreatedBy], [DemoMediaUrl], [Description], [Equipment], [GymId], [Instructions], [IsActive], [muscle_groups], [Name], [NameAr], [Scope])
VALUES ('a1b2c3e0-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Kettlebell', NULL, NULL, CAST(1 AS bit), N'Back', N'Kettlebell Swing', N'أرجحة الكيتل بل', N'Global'),
('a1b2c3e1-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Overhead Press (Military Press)', N'الضغط فوق الرأس (الضغط العسكري)', N'Global'),
('a1b2c3e2-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Seated Barbell Press', N'ضغط الأكتاف بالبار جالساً', N'Global'),
('a1b2c3e3-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Push Press', N'بوش برس', N'Global'),
('a1b2c3e4-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Back', N'Neutral-Grip Pull-Ups', N'العقلة بقبضة محايدة', N'Global'),
('a1b2c3e5-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Back', N'Inverted Row', N'السحب المقلوب', N'Global'),
('a1b2c3e6-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Back', N'Back Extension', N'تمديد الظهر', N'Global'),
('a1b2c3e7-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Back', N'Hyperextension', N'هايبر إكستنشن', N'Global'),
('a1b2c3e8-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Dumbbell Lateral Raise', N'الرفع الجانبي بالدمبل', N'Global'),
('a1b2c3e9-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Dumbbell Front Raise', N'الرفع الأمامي بالدمبل', N'Global'),
('a1b2c3ea-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Dumbbell Rear Delt Fly', N'تفتيح الكتف الخلفي بالدمبل', N'Global'),
('a1b2c3eb-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Dumbbell Upright Row', N'السحب العمودي بالدمبل', N'Global'),
('a1b2c3ec-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Barbell Upright Row', N'السحب العمودي بالبار', N'Global'),
('a1b2c3ed-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Dumbbell Shoulder Press', N'ضغط الأكتاف بالدمبل', N'Global'),
('a1b2c3ee-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Seated Dumbbell Press', N'ضغط الأكتاف بالدمبل جالساً', N'Global'),
('a1b2c3ef-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Shoulders', N'Arnold Press', N'ضغط أرنولد', N'Global'),
('a1b2c3f0-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Back', N'Wide-Grip Lat Pulldown', N'السحب العالي بقبضة واسعة', N'Global'),
('a1b2c3f1-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Back', N'Close-Grip Lat Pulldown', N'السحب العالي بقبضة ضيقة', N'Global'),
('a1b2c3f2-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Back', N'Reverse-Grip Lat Pulldown', N'السحب العالي بقبضة معكوسة', N'Global'),
('a1b2c3f3-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Back', N'Seated Cable Row', N'السحب الأرضي بالكابل', N'Global'),
('a1b2c3f4-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Dumbbell Deadlift', N'الرفعة الميتة بالدمبل', N'Global'),
('a1b2c3f5-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Dumbbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Dumbbell Shrug', N'هز الأكتاف بالدمبل', N'Global'),
('a1b2c3f6-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Barbell', NULL, NULL, CAST(1 AS bit), N'Back', N'Barbell Shrug', N'هز الأكتاف بالبار', N'Global'),
('a1b2c3f7-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Back', N'Lat Pulldown', N'السحب العالي', N'Global'),
('a1b2c3f8-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Back', N'Chest-Supported Row Machine', N'جهاز السحب بدعم الصدر', N'Global'),
('a1b2c3f9-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Back', N'Smith Machine Bent-Over Row', N'سحب مع الانحناء على جهاز سميث', N'Global'),
('a1b2c3fa-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Back', N'Pull-Ups', N'العقلة', N'Global'),
('a1b2c3fb-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Bodyweight', NULL, NULL, CAST(1 AS bit), N'Back', N'Chin-Ups', N'العقلة بقبضة معكوسة', N'Global'),
('a1b2c3fc-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Back', N'Single-Arm Cable Row', N'سحب الكابل بذراع واحدة', N'Global'),
('a1b2c3fd-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Cable', NULL, NULL, CAST(1 AS bit), N'Back', N'Straight-Arm Pulldown', N'السحب بذراعين مستقيمتين', N'Global'),
('a1b2c3fe-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Back', N'Machine Row', N'السحب على الجهاز', N'Global'),
('a1b2c3ff-e5f6-7890-abcd-ef1234567890', N'Strength', NULL, NULL, NULL, N'Machine', NULL, NULL, CAST(1 AS bit), N'Back', N'Machine Lat Pulldown', N'السحب العالي على الجهاز', N'Global');
IF EXISTS (SELECT * FROM [sys].[identity_columns] WHERE [name] IN (N'Id', N'Category', N'CreatedBy', N'DemoMediaUrl', N'Description', N'Equipment', N'GymId', N'Instructions', N'IsActive', N'muscle_groups', N'Name', N'NameAr', N'Scope') AND [object_id] = OBJECT_ID(N'[training].[exercises]'))
    SET IDENTITY_INSERT [training].[exercises] OFF;
GO


CREATE INDEX [IX_challenge_awards_GymId_DeliveredAt] ON [training].[challenge_awards] ([GymId], [DeliveredAt]);
GO


CREATE UNIQUE INDEX [IX_challenge_awards_GymId_TraineeId] ON [training].[challenge_awards] ([GymId], [TraineeId]);
GO


CREATE INDEX [IX_exercises_Category] ON [training].[exercises] ([Category]);
GO


CREATE INDEX [IX_exercises_GymId] ON [training].[exercises] ([GymId]);
GO


CREATE INDEX [IX_exercises_Name_GymId] ON [training].[exercises] ([Name], [GymId]);
GO


CREATE INDEX [IX_exercises_Scope] ON [training].[exercises] ([Scope]);
GO


CREATE INDEX [IX_log_sets_WorkoutLogId_ExerciseId_SetNumber] ON [training].[log_sets] ([WorkoutLogId], [ExerciseId], [SetNumber]);
GO


CREATE UNIQUE INDEX [IX_plan_program_unlocks_GymId_TraineeId_TrainerId] ON [training].[plan_program_unlocks] ([GymId], [TraineeId], [TrainerId]);
GO


CREATE INDEX [IX_plan_templates_GymId_OwnerTrainerId] ON [training].[plan_templates] ([GymId], [OwnerTrainerId]);
GO


CREATE INDEX [IX_plan_templates_GymId_Scope_IsArchived] ON [training].[plan_templates] ([GymId], [Scope], [IsArchived]);
GO


CREATE UNIQUE INDEX [UX_plan_templates_sample] ON [training].[plan_templates] ([GymId], [SampleKey]) WHERE [SampleKey] IS NOT NULL;
GO


CREATE INDEX [IX_plan_workout_completions_GymId_PlanId] ON [training].[plan_workout_completions] ([GymId], [PlanId]);
GO


CREATE INDEX [IX_plan_workout_completions_GymId_SessionId] ON [training].[plan_workout_completions] ([GymId], [SessionId]) WHERE [SessionId] IS NOT NULL;
GO


CREATE INDEX [IX_plan_workout_completions_GymId_TraineeId_CompletedOn] ON [training].[plan_workout_completions] ([GymId], [TraineeId], [CompletedOn]);
GO


CREATE UNIQUE INDEX [UX_plan_workout_completions_client] ON [training].[plan_workout_completions] ([TraineeId], [ClientId]);
GO


CREATE UNIQUE INDEX [IX_program_weeks_ProgramId_WeekNumber] ON [training].[program_weeks] ([ProgramId], [WeekNumber]);
GO


CREATE INDEX [IX_programs_IsTemplate] ON [training].[programs] ([IsTemplate]);
GO


CREATE INDEX [IX_programs_TrainerId_GymId] ON [training].[programs] ([TrainerId], [GymId]);
GO


CREATE INDEX [IX_remote_workout_configs_ClientId_GymId_IsActive] ON [training].[remote_workout_configs] ([ClientId], [GymId], [IsActive]);
GO


CREATE UNIQUE INDEX [IX_remote_workout_configs_TrainerId_ClientId_GymId] ON [training].[remote_workout_configs] ([TrainerId], [ClientId], [GymId]);
GO


CREATE UNIQUE INDEX [IX_training_plan_settings_GymId] ON [training].[training_plan_settings] ([GymId]);
GO


CREATE INDEX [IX_training_plans_GymId_TraineeId_CreatedAt] ON [training].[training_plans] ([GymId], [TraineeId], [CreatedAt]);
GO


CREATE INDEX [IX_training_plans_GymId_TrainerId_Status] ON [training].[training_plans] ([GymId], [TrainerId], [Status]);
GO


CREATE UNIQUE INDEX [UX_training_plans_active_trainee] ON [training].[training_plans] ([GymId], [TraineeId]) WHERE [Status] = 'Active';
GO


CREATE INDEX [IX_workout_assignments_ClientId_GymId_Status] ON [training].[workout_assignments] ([ClientId], [GymId], [Status]);
GO


CREATE INDEX [IX_workout_assignments_TrainerId_ClientId_GymId] ON [training].[workout_assignments] ([TrainerId], [ClientId], [GymId]);
GO


CREATE INDEX [IX_workout_exercises_WorkoutId_Order] ON [training].[workout_exercises] ([WorkoutId], [Order]);
GO


CREATE UNIQUE INDEX [IX_workout_logs_UserId_Date_WorkoutId] ON [training].[workout_logs] ([UserId], [Date], [WorkoutId]) WHERE [WorkoutId] IS NOT NULL;
GO


CREATE INDEX [IX_workout_logs_UserId_GymId] ON [training].[workout_logs] ([UserId], [GymId]);
GO


CREATE INDEX [IX_workouts_IsTemplate] ON [training].[workouts] ([IsTemplate]);
GO


CREATE INDEX [IX_workouts_TrainerId_GymId] ON [training].[workouts] ([TrainerId], [GymId]);
GO
