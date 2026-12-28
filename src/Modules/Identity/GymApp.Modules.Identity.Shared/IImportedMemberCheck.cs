namespace GymApp.Modules.Identity.Shared;

/// <summary>One member row of an import sheet, as far as deciding who the person is.</summary>
public sealed record ImportedMemberRow(Guid GymId, string MemberNumber, string Phone)
{
    public string? Gender { get; init; }
}

/// <summary>
/// Whether a row can become a member. <see cref="Phone"/> is the number as it is stored, so two
/// spellings of one phone compare equal; <see cref="Problem"/> is null when the row is fine.
/// </summary>
public sealed record ImportedMemberVerdict(string? Phone, ImportedMemberProblem? Problem)
{
    /// <summary>A cell the gym should look at, though the member is imported all the same.</summary>
    public ImportedMemberProblem? Remark { get; init; }
}

/// <summary>What is wrong with a row: the sheet's column and why, in words for the error report.</summary>
public sealed record ImportedMemberProblem(string Column, string Message);

/// <summary>
/// Asks Identity, before a data import delivers its rows, whether a row can become a member. The
/// rows are delivered later and one by one, too late to tell the gym that somebody was left out.
/// Implementation lives in the Identity module infrastructure.
/// </summary>
public interface IImportedMemberCheck
{
    Task<ImportedMemberVerdict> CheckAsync(ImportedMemberRow row, CancellationToken cancellationToken = default);
}
