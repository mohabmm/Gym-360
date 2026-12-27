using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Gyms.Infrastructure.Jobs;

/// <summary>A member as written in the sheet; the phone is null when it could not be read.</summary>
internal sealed record SheetMember(string Number, string? Phone);

/// <summary>Whose numbers and phones the sheet has used so far, and whose rows were refused.</summary>
internal sealed class ImportedSheetMembers
{
    private readonly Dictionary<string, string> _numberByPhone = new();
    private readonly HashSet<string> _taken = new(StringComparer.OrdinalIgnoreCase);
    private readonly HashSet<string> _refused = new(StringComparer.OrdinalIgnoreCase);

    public void Take(SheetMember member)
    {
        _taken.Add(member.Number);
        _numberByPhone[member.Phone!] = member.Number;
    }

    // The same row twice: the second copy is dropped, the person's payments still count.
    public void Refuse(SheetMember member)
    {
        if (!IsSamePersonAgain(member))
            _refused.Add(member.Number);
    }

    public bool IsTaken(string number) => _taken.Contains(number);

    public bool IsRefused(string number) => _refused.Contains(number);

    public ImportedMemberProblem? RepeatedIn(SheetMember member)
    {
        if (_numberByPhone.TryGetValue(member.Phone!, out var other))
            return new("Phone", $"member '{other}' in this sheet has the same phone");
        return _taken.Contains(member.Number)
            ? new("MemberNumber", $"'{member.Number}' is written for two members in this sheet")
            : null;
    }

    private bool IsSamePersonAgain(SheetMember member) =>
        member.Phone is not null
        && _numberByPhone.TryGetValue(member.Phone, out var number)
        && string.Equals(number, member.Number, StringComparison.OrdinalIgnoreCase);
}
