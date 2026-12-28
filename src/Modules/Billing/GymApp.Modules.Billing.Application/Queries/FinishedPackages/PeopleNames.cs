using GymApp.Modules.Identity.Shared;

namespace GymApp.Modules.Billing.Application.Queries.FinishedPackages;

internal static class PeopleNames
{
    /// <summary>The person's full name; empty for someone unknown.</summary>
    public static string FullNameOf(this IReadOnlyDictionary<Guid, UserProfileInfo> people, Guid id) =>
        people.TryGetValue(id, out var person) ? $"{person.FirstName} {person.LastName}".Trim() : string.Empty;
}
