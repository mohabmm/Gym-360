namespace GymApp.Common.Infrastructure.Tenancy.Provisioning;

/// <summary>
/// Schema-agnostic, idempotent T-SQL that puts an Arabic exercise name of ours right in the library of
/// every existing gym: the library is copied once, when the gym opens. "Dead Bug" was translated word for
/// word, so a member read "the dead insect exercise". A name the gym chose itself is left alone.
/// </summary>
public static class ExerciseNamesSchemaPatch
{
    public const string Sql = @"
SET QUOTED_IDENTIFIER ON;
DECLARE @patch nvarchar(max) = N'';
SELECT @patch = @patch + N'
UPDATE ' + QUOTENAME(s.name) + N'.exercises SET [NameAr] = N''ديد باج''
WHERE [Id] = ''a1b2c36d-e5f6-7890-abcd-ef1234567890'' AND [NameAr] = N''تمرين الحشرة الميتة'';'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.exercises', 'U') IS NOT NULL
  AND COL_LENGTH(s.name + N'.exercises', 'NameAr') IS NOT NULL;
IF LEN(@patch) > 0 EXEC sp_executesql @patch;";
}
