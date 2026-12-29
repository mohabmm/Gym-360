IF SCHEMA_ID(N'nutrition') IS NULL EXEC(N'CREATE SCHEMA [nutrition];');
GO


CREATE TABLE [nutrition].[food_database] (
    [Id] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [NameArabic] nvarchar(200) NOT NULL,
    [ServingSize] decimal(8,2) NOT NULL,
    [ServingUnit] nvarchar(50) NOT NULL,
    [CaloriesPerServing] decimal(8,2) NOT NULL,
    [ProteinPerServing] decimal(8,2) NOT NULL,
    [CarbsPerServing] decimal(8,2) NOT NULL,
    [FatPerServing] decimal(8,2) NOT NULL,
    [Category] nvarchar(100) NOT NULL,
    [IsActive] bit NOT NULL DEFAULT CAST(1 AS bit),
    CONSTRAINT [PK_food_database] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [nutrition].[food_logs] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Date] date NOT NULL,
    [total_calories] decimal(10,2) NOT NULL,
    [total_protein] decimal(10,2) NOT NULL,
    [total_carbs] decimal(10,2) NOT NULL,
    [total_fat] decimal(10,2) NOT NULL,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_food_logs] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [nutrition].[meal_plans] (
    [Id] uniqueidentifier NOT NULL,
    [TrainerId] uniqueidentifier NOT NULL,
    [ClientId] uniqueidentifier NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Name] nvarchar(200) NOT NULL,
    [Description] nvarchar(2000) NULL,
    [DailyCalorieTarget] decimal(10,2) NOT NULL,
    [macro_protein_grams] decimal(10,2) NOT NULL,
    [macro_carbs_grams] decimal(10,2) NOT NULL,
    [macro_fat_grams] decimal(10,2) NOT NULL,
    [IsTemplate] bit NOT NULL DEFAULT CAST(0 AS bit),
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    [StoppedAt] datetime2 NULL,
    CONSTRAINT [PK_meal_plans] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [nutrition].[water_logs] (
    [Id] uniqueidentifier NOT NULL,
    [UserId] uniqueidentifier NOT NULL,
    [GymId] uniqueidentifier NOT NULL,
    [Date] date NOT NULL,
    [TotalMl] int NOT NULL,
    [TargetMl] int NOT NULL DEFAULT 2000,
    [CreatedAt] datetime2 NOT NULL,
    [UpdatedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_water_logs] PRIMARY KEY ([Id])
);
GO


CREATE TABLE [nutrition].[meal_entries] (
    [Id] uniqueidentifier NOT NULL,
    [FoodLogId] uniqueidentifier NOT NULL,
    [MealType] nvarchar(20) NOT NULL,
    [TotalCalories] decimal(10,2) NOT NULL,
    [TotalProtein] decimal(10,2) NOT NULL,
    [TotalCarbs] decimal(10,2) NOT NULL,
    [TotalFat] decimal(10,2) NOT NULL,
    [food_items] nvarchar(max) NULL,
    CONSTRAINT [PK_meal_entries] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_meal_entries_food_logs_FoodLogId] FOREIGN KEY ([FoodLogId]) REFERENCES [nutrition].[food_logs] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [nutrition].[meal_plan_days] (
    [Id] uniqueidentifier NOT NULL,
    [MealPlanId] uniqueidentifier NOT NULL,
    [DayOfWeek] int NOT NULL,
    [alternatives] nvarchar(max) NULL,
    [planned_meals] nvarchar(max) NULL,
    CONSTRAINT [PK_meal_plan_days] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_meal_plan_days_meal_plans_MealPlanId] FOREIGN KEY ([MealPlanId]) REFERENCES [nutrition].[meal_plans] ([Id]) ON DELETE CASCADE
);
GO


CREATE TABLE [nutrition].[water_entries] (
    [Id] uniqueidentifier NOT NULL,
    [WaterLogId] uniqueidentifier NOT NULL,
    [AmountMl] int NOT NULL,
    [LoggedAt] datetime2 NOT NULL,
    CONSTRAINT [PK_water_entries] PRIMARY KEY ([Id]),
    CONSTRAINT [FK_water_entries_water_logs_WaterLogId] FOREIGN KEY ([WaterLogId]) REFERENCES [nutrition].[water_logs] ([Id]) ON DELETE CASCADE
);
GO


CREATE INDEX [IX_food_database_category] ON [nutrition].[food_database] ([Category]);
GO


CREATE INDEX [IX_food_database_name] ON [nutrition].[food_database] ([Name]);
GO


CREATE INDEX [IX_food_database_name_arabic] ON [nutrition].[food_database] ([NameArabic]);
GO


CREATE UNIQUE INDEX [IX_food_logs_user_gym_date] ON [nutrition].[food_logs] ([UserId], [GymId], [Date]);
GO


CREATE INDEX [IX_meal_entries_food_log] ON [nutrition].[meal_entries] ([FoodLogId]);
GO


CREATE INDEX [IX_meal_plan_days_meal_plan] ON [nutrition].[meal_plan_days] ([MealPlanId]);
GO


CREATE INDEX [IX_meal_plans_client_gym] ON [nutrition].[meal_plans] ([ClientId], [GymId]);
GO


CREATE INDEX [IX_meal_plans_trainer_gym] ON [nutrition].[meal_plans] ([TrainerId], [GymId]);
GO


CREATE INDEX [IX_water_entries_water_log] ON [nutrition].[water_entries] ([WaterLogId]);
GO


CREATE UNIQUE INDEX [IX_water_logs_user_date] ON [nutrition].[water_logs] ([UserId], [Date]);
GO


CREATE INDEX [IX_water_logs_user_gym] ON [nutrition].[water_logs] ([UserId], [GymId]);
GO
