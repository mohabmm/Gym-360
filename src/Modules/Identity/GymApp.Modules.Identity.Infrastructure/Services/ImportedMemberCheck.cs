using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Identity.Infrastructure.Services;

internal sealed class ImportedMemberCheck : IImportedMemberCheck
{
    private readonly IUserRepository _users;
    private readonly IGymMemberLookup _memberNumbers;

    public ImportedMemberCheck(IUserRepository users, IGymMemberLookup memberNumbers)
    {
        _users = users;
        _memberNumbers = memberNumbers;
    }

    public async Task<ImportedMemberVerdict> CheckAsync(ImportedMemberRow row, CancellationToken cancellationToken = default)
    {
        var phone = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(row.Phone));
        if (phone.IsFailure)
            return new ImportedMemberVerdict(null, new("Phone", $"'{row.Phone}' is not a phone number"));

        var person = await _users.GetByPhoneAsync(phone.Value, cancellationToken);
        var problem = ProblemWithPerson(person, row)
                      ?? await ProblemWithNumberAsync(row, person, cancellationToken);

        return new ImportedMemberVerdict(phone.Value.Value, problem) { Remark = person is null ? RemarkOnGender(row.Gender) : null };
    }

    // An account says man or woman and nothing else, so a word we don't know becomes a man: the gym must hear it.
    private static ImportedMemberProblem? RemarkOnGender(string? written) =>
        string.IsNullOrWhiteSpace(written) || WrittenGender.Read(written) is not null
            ? null
            : new("Gender", $"'{written}' is not understood as Male or Female (Male is used)");

    private static ImportedMemberProblem? ProblemWithPerson(User? person, ImportedMemberRow row)
    {
        if (person is null)
            return null;
        if (person.Role != UserRole.Trainee)
            return new("Phone", "this phone belongs to a coach or staff account");

        var membership = person.GymMemberships.FirstOrDefault(m => m.IsActive);
        if (membership is null)
            return null;
        if (membership.GymId != row.GymId)
            return new("Phone", "this person is an active member of another gym");
        return membership.MemberNumber == row.MemberNumber
            ? null
            : new("MemberNumber", $"this person is already a member here with number '{membership.MemberNumber}'");
    }

    // Payments, packages and InBody rows find their member by number. A number that already belongs
    // to somebody else here would put one member's money on another member's account.
    private async Task<ImportedMemberProblem?> ProblemWithNumberAsync(
        ImportedMemberRow row, User? person, CancellationToken cancellationToken)
    {
        var holder = await _memberNumbers.GetUserIdByMemberNumberAsync(row.GymId, row.MemberNumber, cancellationToken);
        return holder is null || holder == person?.Id
            ? null
            : new("MemberNumber", $"'{row.MemberNumber}' already belongs to another member of this gym");
    }
}
