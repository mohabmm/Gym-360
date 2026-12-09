namespace GymApp.Common.Infrastructure.Tenancy.Provisioning;

/// <summary>
/// Schema-agnostic, idempotent T-SQL for pt.success_stories in every schema that has
/// <c>progress_photos</c> (legacy <c>progress</c> and per-gym <c>g{N}_progress</c>): adds the
/// <c>StorageKey</c> column (uploaded image files) and creates the <c>success_stories</c> table.
/// Per-gym tables are created from the EF model and never migrated, so existing gyms need this on
/// deploy. Mirrors ProgressPhotoConfiguration and SuccessStoryConfiguration. Adds only; never
/// alters or drops data.
/// </summary>
public static class SuccessStoriesSchemaPatch
{
    public const string Sql = @"
SET QUOTED_IDENTIFIER ON;
DECLARE @patch nvarchar(max) = N'';
SELECT @patch = @patch + N'
IF COL_LENGTH(' + QUOTENAME(s.name + N'.progress_photos', '''') + N', ''StorageKey'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.[progress_photos] ADD [StorageKey] nvarchar(120) NULL;
IF OBJECT_ID(' + QUOTENAME(s.name + N'.success_stories', '''') + N', ''U'') IS NULL
BEGIN
    CREATE TABLE ' + QUOTENAME(s.name) + N'.[success_stories] (
        [Id]               uniqueidentifier NOT NULL,
        [UserId]           uniqueidentifier NOT NULL,
        [GymId]            uniqueidentifier NOT NULL,
        [TrainerId]        uniqueidentifier NULL,
        [Goal]             nvarchar(20)     NULL,
        [BeforePhotoId]    uniqueidentifier NOT NULL,
        [AfterPhotoId]     uniqueidentifier NOT NULL,
        [Weeks]            int              NOT NULL,
        [WeightChangeKg]   decimal(6,2)     NULL,
        [DisplayName]      nvarchar(40)     NULL,
        [ConsentText]      nvarchar(1000)   NOT NULL,
        [ConsentGrantedAt] datetime2        NOT NULL,
        [Status]           nvarchar(20)     NOT NULL,
        [ModeratedBy]      uniqueidentifier NULL,
        [ModeratedAt]      datetime2        NULL,
        [WithdrawnAt]      datetime2        NULL,
        [CreatedAt]        datetime2        NOT NULL,
        CONSTRAINT ' + QUOTENAME(N'PK_' + s.name + N'_success_stories') + N' PRIMARY KEY ([Id])
    );
    CREATE INDEX [IX_success_stories_gym_status] ON ' + QUOTENAME(s.name) + N'.[success_stories] ([GymId], [Status]);
    CREATE INDEX [IX_success_stories_user_gym] ON ' + QUOTENAME(s.name) + N'.[success_stories] ([UserId], [GymId]);
END;'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.progress_photos', 'U') IS NOT NULL;
IF LEN(@patch) > 0 EXEC sp_executesql @patch;";
}
