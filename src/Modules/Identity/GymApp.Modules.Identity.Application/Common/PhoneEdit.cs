using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Common;

/// <summary>
/// What a phone typed on an edit form means for the stored number. The edit screens send the
/// phone box on every save, so "nothing typed" and "same number, any spelling" both mean
/// "leave it"; anything else must be a real number (it goes through the same normaliser as
/// add-member, so "01001596189" and «٠١٠٠١٥٩٦١٨٩» become "+201001596189") or the edit is refused.
/// Before this the edit path skipped the normaliser and silently kept the old number.
/// </summary>
internal readonly record struct PhoneEdit(PhoneNumber? NewNumber, bool IsInvalid)
{
    private static readonly PhoneEdit Unchanged = new(null, false);
    private static readonly PhoneEdit Invalid = new(null, true);

    public static PhoneEdit Read(string? typed, PhoneNumber current)
    {
        if (string.IsNullOrWhiteSpace(typed) || typed.Trim() == current.Value)
            return Unchanged;

        var parsed = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(typed));
        if (parsed.IsFailure)
            return Invalid;

        return parsed.Value.Equals(current) ? Unchanged : new PhoneEdit(parsed.Value, false);
    }
}
