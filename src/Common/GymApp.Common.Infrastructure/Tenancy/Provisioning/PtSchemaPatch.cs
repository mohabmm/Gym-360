namespace GymApp.Common.Infrastructure.Tenancy.Provisioning;

/// <summary>
/// Schema-agnostic, idempotent T-SQL that adds the PT-module columns to every
/// <c>session_packages</c>, <c>session_package_templates</c>, <c>package_usage</c>, <c>payments</c>, <c>sessions</c> and <c>session_exercise_logs</c> table (legacy and
/// per-gym schemas). Mirrors the EF model in SessionPackageConfiguration / SessionPackageTemplateConfiguration / SessionConfiguration /
/// SessionExerciseLogConfiguration.
/// </summary>
public static class PtSchemaPatch
{
    private const string AddColumn = @"
IF COL_LENGTH(' + QUOTENAME(s.name + N'.{0}', '''') + N', ''{1}'') IS NULL
    ALTER TABLE ' + QUOTENAME(s.name) + N'.{0} ADD [{1}] {2};";

    private static readonly (string Table, string Column, string Definition)[] Columns =
    {
        ("session_packages", "IsTrial", "bit NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_session_packages_IsTrial') + N' DEFAULT 0"),
        ("session_packages", "ExhaustedAt", "datetime2 NULL"),
        ("session_packages", "MilestonesSent", "int NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_session_packages_MilestonesSent') + N' DEFAULT 0"),
        ("session_packages", "RecapNote", "nvarchar(500) NULL"),
        ("session_packages", "RecommendedSessions", "int NULL"),
        ("session_packages", "RecapSentAt", "datetime2 NULL"),
        ("session_packages", "NotPaidYet", "bit NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_session_packages_NotPaidYet') + N' DEFAULT 0"),
        ("session_packages", "SoldByTrainerId", "uniqueidentifier NULL"),
        ("session_packages", "CancelledSessions", "int NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_session_packages_CancelledSessions') + N' DEFAULT 0"),
        ("session_packages", "MoneyChanges", "int NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_session_packages_MoneyChanges') + N' DEFAULT 0"),
        ("session_packages", "CancelledAt", "datetime2 NULL"),
        ("session_packages", "CancelledBy", "uniqueidentifier NULL"),
        ("session_packages", "CancelReason", "nvarchar(500) NULL"),
        ("session_packages", "PriceBefore", "decimal(10,2) NULL"),
        ("session_packages", "PriceCorrectedAt", "datetime2 NULL"),
        ("session_packages", "PriceCorrectedBy", "uniqueidentifier NULL"),
        ("session_packages", "PriceCorrectionReason", "nvarchar(500) NULL"),
        ("package_usage", "TrainerId", "uniqueidentifier NULL"),
        ("payments", "VoidedAt", "datetime2 NULL"),
        ("payments", "VoidedBy", "uniqueidentifier NULL"),
        ("sessions", "IsQuickLog", "bit NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_sessions_IsQuickLog') + N' DEFAULT 0"),
        ("sessions", "MemberConfirmation", "int NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_sessions_MemberConfirmation') + N' DEFAULT 0"),
        ("sessions", "MemberRespondedAt", "datetime2 NULL"),
        ("sessions", "DisputeReason", "nvarchar(500) NULL"),
        ("sessions", "TakenBackBy", "uniqueidentifier NULL"),
        ("sessions", "DayLabel", "nvarchar(40) NULL"),
        ("session_exercise_logs", "TargetSets", "int NULL"),
        ("session_exercise_logs", "TargetReps", "nvarchar(50) NULL"),
        ("session_exercise_logs", "TargetWeight", "decimal(8,2) NULL"),
        ("session_exercise_logs", "TargetSeconds", "int NULL"),
        ("session_exercise_logs", "Measure", "int NOT NULL CONSTRAINT ' + QUOTENAME(N'DF_' + s.name + N'_session_exercise_logs_Measure') + N' DEFAULT 0"),
        ("session_exercise_logs", "SetEntries", "nvarchar(max) NULL"),
        ("session_package_templates", "ValidityDays", "int NULL"),
        ("package_interests", "RequestedTemplateId", "uniqueidentifier NULL"),
        ("package_interests", "RequestedSessions", "int NULL"),
        ("package_interests", "RequestedPackageName", "nvarchar(100) NULL"),
    };

    public static string Sql { get; } = Build();

    private static string Build()
    {
        var parts = Columns
            .GroupBy(c => c.Table)
            .Select(table => $@"
SELECT @patch = @patch + N'{string.Concat(table.Select(c => string.Format(AddColumn, c.Table, c.Column, c.Definition)))}'
FROM sys.schemas s
WHERE OBJECT_ID(s.name + N'.{table.Key}', 'U') IS NOT NULL;");

        // Tables come after the columns: package_interests (pt.package_interest) is created
        // wherever session_packages exists.
        return $@"
SET QUOTED_IDENTIFIER ON;
DECLARE @patch nvarchar(max) = N'';
{string.Concat(parts)}
IF LEN(@patch) > 0 EXEC sp_executesql @patch;
{PackageInterestsSchemaPatch.Sql}";
    }
}
