using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Infrastructure.Jobs;

/// <summary>
/// Moves the rows that would get lost, land on the wrong person or be counted twice to the error
/// report. They are delivered to the other modules later, one by one, where a row nobody can use is
/// only written to the server's log: the gym saw "Completed" and never learned that a member, a payment
/// or a sold package was left out.
/// </summary>
internal sealed class DataImportRowCheck
{
    private readonly IImportedMemberCheck _memberCheck;
    private readonly IGymMemberLookup _memberLookup;
    private readonly ImportedMoneyRows _money;

    public DataImportRowCheck(IImportedMemberCheck memberCheck, IGymMemberLookup memberLookup, ImportedMoneyRows money)
    {
        _memberCheck = memberCheck;
        _memberLookup = memberLookup;
        _money = money;
    }

    public async Task<ParsedImport> SetAsideUnusableRowsAsync(ParsedImport parsed, Guid gymId, CancellationToken ct)
    {
        var sheet = new Sheet(gymId, new ImportedSheetMembers(), parsed.Errors.ToList());

        var members = await UsableMembersAsync(parsed.Members, sheet, ct);
        var payments = await WithKnownMemberAsync(parsed.Payments, p => new("Payments", p.RowNumber, p.MemberNumber), sheet, ct);
        var packages = await WithKnownMemberAsync(parsed.Packages, p => new("Sessions", p.RowNumber, p.MemberNumber), sheet, ct);
        var inBody = await WithKnownMemberAsync(parsed.InBodyRecords, r => new("InBody", r.RowNumber, r.MemberNumber), sheet, ct);

        return new ParsedImport(
            members,
            await _money.NewPaymentsAsync(payments, sheet.Errors, ct),
            await _money.NewPackagesAsync(await WithKnownCoachAsync(packages, sheet, ct), sheet.Errors, ct),
            inBody,
            sheet.Errors);
    }

    private async Task<List<DataImportMemberIntegrationEvent>> UsableMembersAsync(
        IReadOnlyList<DataImportMemberIntegrationEvent> rows, Sheet sheet, CancellationToken ct)
    {
        var usable = new List<DataImportMemberIntegrationEvent>();
        foreach (var row in rows)
        {
            var verdict = await _memberCheck.CheckAsync(new(sheet.GymId, row.MemberNumber, row.Phone) { Gender = row.Gender }, ct);
            var member = new SheetMember(row.MemberNumber, verdict.Phone);
            var problem = verdict.Problem ?? sheet.Members.RepeatedIn(member);
            if (problem is null)
            {
                sheet.Members.Take(member);
                usable.Add(row);
            }
            else
            {
                sheet.Members.Refuse(member);
            }

            if ((problem ?? verdict.Remark) is { } told)
                sheet.Errors.Add(new ImportRowError("Members", row.RowNumber, told.Column, told.Message));
        }

        return usable;
    }

    private async Task<List<T>> WithKnownMemberAsync<T>(
        IReadOnlyList<T> rows, Func<T, RowKey> keyOf, Sheet sheet, CancellationToken ct)
    {
        var usable = new List<T>();
        foreach (var row in rows)
        {
            var key = keyOf(row);
            if (await IsKnownMemberAsync(key, sheet, ct))
                usable.Add(row);
            else
                sheet.Errors.Add(new ImportRowError(key.SheetName, key.RowNumber, "MemberNumber",
                    $"no single member of this gym has number '{key.MemberNumber}'"));
        }

        return usable;
    }

    // A number whose member row was refused is not looked up: it may belong to somebody else here.
    private async Task<bool> IsKnownMemberAsync(RowKey row, Sheet sheet, CancellationToken ct) =>
        !sheet.Members.IsRefused(row.MemberNumber)
        && (sheet.Members.IsTaken(row.MemberNumber)
            || await _memberLookup.GetUserIdByMemberNumberAsync(sheet.GymId, row.MemberNumber, ct) is not null);

    // Founder decision Q35 (g): a package whose coach can't be found is skipped and reported.
    private async Task<List<DataImportSessionPackageIntegrationEvent>> WithKnownCoachAsync(
        List<DataImportSessionPackageIntegrationEvent> rows, Sheet sheet, CancellationToken ct)
    {
        var usable = new List<DataImportSessionPackageIntegrationEvent>();
        foreach (var row in rows)
        {
            var coach = row.TrainerMemberNumber ?? string.Empty;
            if (await _memberLookup.GetUserIdByMemberNumberAsync(sheet.GymId, coach, ct) is not null)
                usable.Add(row);
            else
                sheet.Errors.Add(new ImportRowError("Sessions", row.RowNumber, "TrainerPhone",
                    $"no coach of this gym has phone '{coach}': add the coach first, then upload a sheet with only the rows that failed"));
        }

        return usable;
    }

    private sealed record RowKey(string SheetName, int RowNumber, string MemberNumber);

    /// <summary>What has been read so far: the sheet's members, and what went wrong.</summary>
    private sealed record Sheet(Guid GymId, ImportedSheetMembers Members, List<ImportRowError> Errors);
}
