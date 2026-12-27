using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Infrastructure.Jobs;

/// <summary>
/// Moves the rows that would get lost, or land on the wrong person, to the error report. They are
/// delivered to the other modules later, one by one, where a row nobody can use is only written to
/// the server's log: the gym saw "Completed" and never learned that a member, a payment or a sold
/// package was left out.
/// </summary>
internal sealed class DataImportRowCheck
{
    private readonly IImportedMemberCheck _memberCheck;
    private readonly IGymMemberLookup _memberLookup;

    public DataImportRowCheck(IImportedMemberCheck memberCheck, IGymMemberLookup memberLookup)
    {
        _memberCheck = memberCheck;
        _memberLookup = memberLookup;
    }

    public async Task<ParsedImport> SetAsideUnusableRowsAsync(ParsedImport parsed, Guid gymId, CancellationToken ct)
    {
        var sheet = new Sheet(gymId, parsed.Errors.ToList());

        var members = await UsableMembersAsync(parsed.Members, sheet, ct);
        var payments = await WithKnownMemberAsync(parsed.Payments, p => new("Payments", p.RowNumber, p.MemberNumber), sheet, ct);
        var packages = await WithKnownMemberAsync(parsed.Packages, p => new("Sessions", p.RowNumber, p.MemberNumber), sheet, ct);
        var inBody = await WithKnownMemberAsync(parsed.InBodyRecords, r => new("InBody", r.RowNumber, r.MemberNumber), sheet, ct);

        return new ParsedImport(members, payments, await WithKnownCoachAsync(packages, sheet, ct), inBody, sheet.Errors);
    }

    private async Task<List<DataImportMemberIntegrationEvent>> UsableMembersAsync(
        IReadOnlyList<DataImportMemberIntegrationEvent> rows, Sheet sheet, CancellationToken ct)
    {
        var usable = new List<DataImportMemberIntegrationEvent>();
        foreach (var row in rows)
        {
            var verdict = await _memberCheck.CheckAsync(new(sheet.GymId, row.MemberNumber, row.Phone), ct);
            var problem = verdict.Problem ?? sheet.RepeatedIn(row.MemberNumber, verdict.Phone!);
            if (problem is null)
            {
                sheet.Take(row.MemberNumber, verdict.Phone!);
                usable.Add(row);
                continue;
            }

            if (!sheet.IsSamePersonAgain(row.MemberNumber, verdict.Phone))
                sheet.Refuse(row.MemberNumber);
            sheet.Errors.Add(new ImportRowError("Members", row.RowNumber, problem.Column, problem.Message));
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
            if (await IsKnownMemberAsync(key.MemberNumber, sheet, ct))
                usable.Add(row);
            else
                sheet.Errors.Add(new ImportRowError(key.SheetName, key.RowNumber, "MemberNumber",
                    $"no single member of this gym has number '{key.MemberNumber}'"));
        }

        return usable;
    }

    // A number whose member row was refused is not looked up: it may belong to somebody else here.
    private async Task<bool> IsKnownMemberAsync(string memberNumber, Sheet sheet, CancellationToken ct) =>
        !sheet.IsRefused(memberNumber)
        && (sheet.IsTaken(memberNumber)
            || await _memberLookup.GetUserIdByMemberNumberAsync(sheet.GymId, memberNumber, ct) is not null);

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
                    $"no coach of this gym has phone '{coach}': add the coach first, then import this row again"));
        }

        return usable;
    }

    private sealed record RowKey(string SheetName, int RowNumber, string MemberNumber);

    /// <summary>What has been read so far: whose numbers and phones are used, and what went wrong.</summary>
    private sealed record Sheet(Guid GymId, List<ImportRowError> Errors)
    {
        private readonly Dictionary<string, string> _numberByPhone = new();
        private readonly HashSet<string> _taken = new(StringComparer.OrdinalIgnoreCase);
        private readonly HashSet<string> _refused = new(StringComparer.OrdinalIgnoreCase);

        public void Take(string memberNumber, string phone)
        {
            _taken.Add(memberNumber);
            _numberByPhone[phone] = memberNumber;
        }

        public void Refuse(string memberNumber) => _refused.Add(memberNumber);

        public bool IsTaken(string memberNumber) => _taken.Contains(memberNumber);

        public bool IsRefused(string memberNumber) => _refused.Contains(memberNumber);

        // The same row twice: the second copy is dropped, the person's payments still count.
        public bool IsSamePersonAgain(string memberNumber, string? phone) =>
            phone is not null
            && _numberByPhone.TryGetValue(phone, out var number)
            && string.Equals(number, memberNumber, StringComparison.OrdinalIgnoreCase);

        public ImportedMemberProblem? RepeatedIn(string memberNumber, string phone)
        {
            if (_numberByPhone.TryGetValue(phone, out var other))
                return new("Phone", $"member '{other}' in this sheet has the same phone");
            return _taken.Contains(memberNumber)
                ? new("MemberNumber", $"'{memberNumber}' is written for two members in this sheet")
                : null;
        }
    }
}
