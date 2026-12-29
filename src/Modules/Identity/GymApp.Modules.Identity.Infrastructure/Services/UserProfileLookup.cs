using System.Linq.Expressions;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Identity.Infrastructure.Services;

internal sealed class UserProfileLookup : IUserProfileLookup
{
    private readonly IdentityDbContext _dbContext;

    public UserProfileLookup(IdentityDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<UserProfileInfo?> GetProfileAsync(
        Guid userId,
        CancellationToken cancellationToken = default)
    {
        var found = await GetProfilesAsync([userId], cancellationToken);
        return found.GetValueOrDefault(userId);
    }

    public async Task<IReadOnlyDictionary<Guid, UserProfileInfo>> GetProfilesAsync(
        IEnumerable<Guid> userIds,
        CancellationToken cancellationToken = default)
    {
        var ids = userIds.Distinct().ToArray();
        if (ids.Length == 0)
            return new Dictionary<Guid, UserProfileInfo>();

        var users = await _dbContext.Users
            .AsNoTracking()
            .Where(u => ids.Contains(u.Id))
            .Select(u => new
            {
                u.Id,
                Email = u.Email.Value,
                Phone = u.PhoneNumber.Value,
                u.FirstName,
                u.LastName,
                u.ProfilePhotoUrl,
                u.Role,
                u.Status,
                u.NationalId
            })
            .ToListAsync(cancellationToken);

        return users.ToDictionary(
            u => u.Id,
            u => new UserProfileInfo
            {
                Id = u.Id,
                Email = u.Email,
                FirstName = u.FirstName,
                LastName = u.LastName,
                PhoneNumber = u.Phone,
                ProfilePhotoUrl = u.ProfilePhotoUrl,
                Role = u.Role.ToRoleClaim(),
                Status = u.Status.ToString().ToLowerInvariant(),
                NationalId = u.NationalId,
            });
    }

    public async Task<IReadOnlyList<Guid>> FilterProfileIdsAsync(
        IReadOnlyCollection<Guid> candidateIds,
        string? search,
        string? status,
        CancellationToken cancellationToken = default)
    {
        var ids = candidateIds.Distinct().ToArray();
        if (ids.Length == 0)
            return Array.Empty<Guid>();

        var query = WhereStatus(
            _dbContext.Users.AsNoTracking().Where(u => ids.Contains(u.Id)),
            status);

        var term = search?.Trim();
        if (string.IsNullOrEmpty(term))
            return await query.Select(u => u.Id).ToListAsync(cancellationToken);

        // Email/PhoneNumber are value-converted (HasConversion in UserConfiguration), so
        // `.Value` only translates inside a PROJECTION, never inside a WHERE/LIKE. Project
        // the candidate rows (bounded to this gym's members) — mirroring GetProfilesAsync —
        // and match the search term in memory.
        var rows = await query
            .Select(u => new
            {
                u.Id,
                u.FirstName,
                u.LastName,
                Email = u.Email.Value,
                Phone = u.PhoneNumber.Value,
            })
            .ToListAsync(cancellationToken);

        // The matching rules (full name, each word, Arabic letter variants, phone digits) live
        // in MemberSearchTerm. The caller pages the returned ids, so paging stays correct.
        var searchTerm = MemberSearchTerm.Parse(term);

        return rows
            .Where(r => searchTerm.Matches(new MemberSearchFields(r.FirstName, r.LastName, r.Email, r.Phone)))
            .Select(r => r.Id)
            .ToList();
    }

    // Status is value-converted to a string column, so an enum equality predicate
    // translates to SQL cleanly. Map the staff UI's member-status vocabulary onto
    // UserStatus: "frozen" is a gym-directory flag handled by the caller (never
    // reaches here); "expired" has no UserStatus backing (no profile constraint).
    private static readonly Dictionary<string, Expression<Func<User, bool>>> WhoHasStatus = new()
    {
        ["active"] = u => u.Status == UserStatus.Active,
        ["inactive"] = u => u.Status != UserStatus.Active && u.Status != UserStatus.Deleted,
        [ProfileStatuses.Deleted] = u => u.Status == UserStatus.Deleted,
    };

    private static IQueryable<User> WhereStatus(IQueryable<User> query, string? status)
    {
        var asked = (status ?? string.Empty).Trim().ToLowerInvariant();
        return WhoHasStatus.TryGetValue(asked, out var hasIt) ? query.Where(hasIt) : query;
    }
}
