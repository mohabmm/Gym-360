using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

internal sealed class GymMemberDirectory : IGymMemberDirectory
{
    /// <summary>The numbers we give are 0001, 0002, …</summary>
    private const int NumberLength = 4;

    private readonly GymsDbContext _dbContext;

    public GymMemberDirectory(GymsDbContext dbContext) => _dbContext = dbContext;

    public async Task<Guid?> FindMemberIdByNumberAsync(Guid gymId, string memberNumber, CancellationToken cancellationToken)
    {
        var typed = AsTyped(memberNumber);
        var spellings = Spellings(typed);
        var found = await _dbContext.GymMembers
            .AsNoTracking()
            .Where(m => m.GymId == gymId && spellings.Contains(m.MemberNumber))
            .Select(m => new { m.MemberId, m.MemberNumber })
            .ToListAsync(cancellationToken);

        return found.OrderByDescending(m => string.Equals(m.MemberNumber, typed, StringComparison.OrdinalIgnoreCase)).FirstOrDefault()?.MemberId;
    }

    /// <summary>The number as typed, an Arabic keyboard's ٤٢ read as 42.</summary>
    private static string AsTyped(string memberNumber) =>
        string.Concat(memberNumber.Trim().Select(c => char.IsDigit(c) ? (char)('0' + (int)char.GetNumericValue(c)) : c));

    /// <summary>Member 0042 says "42" at the desk, and M-1042 says "1042".</summary>
    private static List<string> Spellings(string typed) =>
        typed.StartsWith("M-", StringComparison.OrdinalIgnoreCase) ? [typed] : [typed, "M-" + typed, typed.PadLeft(NumberLength, '0')];

    public async Task<string> RegisterAsync(GymMemberRegistration registration, CancellationToken cancellationToken)
    {
        var existing = await _dbContext.GymMembers.FirstOrDefaultAsync(
            m => m.GymId == registration.GymId && m.MemberId == registration.MemberId, cancellationToken);

        if (existing is null)
            return await AddAsync(registration, cancellationToken);

        Refresh(existing, registration);
        return existing.MemberNumber;
    }

    private static void Refresh(GymMember existing, GymMemberRegistration registration)
    {
        if (!string.IsNullOrWhiteSpace(registration.Section) && existing.Section != registration.Section)
            existing.SetSection(registration.Section);
        if (registration.IsJoiningNow && existing.IsFrozen)
            existing.Unfreeze();
    }

    private async Task<string> AddAsync(GymMemberRegistration registration, CancellationToken ct)
    {
        var number = string.IsNullOrWhiteSpace(registration.PreferredNumber)
            ? await GenerateNextNumberAsync(registration.GymId, ct)
            : registration.PreferredNumber.Trim();

        _dbContext.GymMembers.Add(GymMember
            .Create(registration.GymId, registration.MemberId, number, registration.Section)
            .JoinedOn(registration.JoinedAt ?? DateTime.UtcNow));
        return number;
    }

    public async Task<string?> GetMemberNumberAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken)
    {
        return await _dbContext.GymMembers
            .AsNoTracking()
            .Where(m => m.GymId == gymId && m.MemberId == memberId)
            .Select(m => m.MemberNumber)
            .FirstOrDefaultAsync(cancellationToken);
    }

    private async Task<string> GenerateNextNumberAsync(Guid gymId, CancellationToken ct)
    {
        // Take the highest numeric MemberNumber for the gym and increment.
        // Non-numeric numbers (manually assigned) are ignored by this generator.
        var numbers = await _dbContext.GymMembers
            .AsNoTracking()
            .Where(m => m.GymId == gymId)
            .Select(m => m.MemberNumber)
            .ToListAsync(ct);

        var highest = 0;
        foreach (var n in numbers)
            if (int.TryParse(n, out var v) && v > highest) highest = v;

        return (highest + 1).ToString($"D{NumberLength}");
    }
}
