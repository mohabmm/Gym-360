using GymApp.Common.Domain;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Events;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Domain.Entities;

public sealed class User : Entity
{
    private const string WomensSection = "Womens";

    private readonly List<GymMembership> _gymMemberships = new();
    private readonly List<RefreshToken> _refreshTokens = new();

    private User() { }

    public Email Email { get; private set; } = default!;
    public PhoneNumber PhoneNumber { get; private set; } = default!;
    public string PasswordHash { get; private set; } = default!;

    /// <summary>
    /// They still sign in with a password somebody else chose or that others know: the apps ask
    /// for a new one. False for people added before this was kept, until they type the shared one.
    /// </summary>
    public bool OnFirstPassword { get; private set; }
    public string FirstName { get; private set; } = default!;
    public string LastName { get; private set; } = default!;
    public string? ProfilePhotoUrl { get; private set; }
    public DateTime? DateOfBirth { get; private set; }
    public Gender Gender { get; private set; }

    /// <summary>
    /// Egyptian National ID (14 digits) when known. Optional — captured on data
    /// import / staff create-member to ease migration of legacy gym records.
    /// PDPL-sensitive: exported on data export, purged on account deletion.
    /// </summary>
    public string? NationalId { get; private set; }
    public UserRole Role { get; private set; }
    public UserStatus Status { get; private set; }
    public Language Language { get; private set; }
    public DateTime CreatedAt { get; private set; }
    public DateTime UpdatedAt { get; private set; }

    /// <summary>
    /// Set when this User is the principal of an Owner aggregate (multi-gym tenant root).
    /// Trainees/trainers/staff bind to a single gym via <see cref="GymMemberships"/> instead.
    /// </summary>
    public Guid? OwnerId { get; private set; }

    public IReadOnlyList<GymMembership> GymMemberships => _gymMemberships.AsReadOnly();
    public IReadOnlyList<RefreshToken> RefreshTokens => _refreshTokens.AsReadOnly();

    public static User Create(NewUserDetails details, UserRole role)
    {
        var user = new User
        {
            Id = Guid.NewGuid(),
            Email = details.Email,
            PhoneNumber = details.PhoneNumber,
            PasswordHash = details.PasswordHash,
            OnFirstPassword = details.PasswordGivenByOthers,
            FirstName = details.FirstName,
            LastName = details.LastName,
            Gender = details.Gender,
            DateOfBirth = details.DateOfBirth,
            NationalId = NormalizeNationalId(details.NationalId),
            Role = role,
            Status = UserStatus.PendingVerification,
            Language = details.Language,
            CreatedAt = DateTime.UtcNow,
            UpdatedAt = DateTime.UtcNow
        };

        user.RaiseDomainEvent(new UserRegisteredDomainEvent(user.Id));

        return user;
    }

    public void UpdateProfile(UserProfile profile)
    {
        FirstName = profile.FirstName;
        LastName = profile.LastName;
        ProfilePhotoUrl = profile.ProfilePhotoUrl;
        DateOfBirth = profile.DateOfBirth;
        Language = profile.Language;
        UpdatedAt = DateTime.UtcNow;

        RaiseDomainEvent(new UserProfileUpdatedDomainEvent(Id));
    }

    /// <summary>
    /// Sets the National ID. By default only fills it when currently empty so a
    /// re-run import never clobbers a value already on file; pass overwrite:true
    /// to force-replace (e.g. staff correcting a typo).
    /// </summary>
    public void SetNationalId(string? nationalId, bool overwrite = false)
    {
        var normalized = NormalizeNationalId(nationalId);
        if (normalized is null) return;
        if (!overwrite && !string.IsNullOrWhiteSpace(NationalId)) return;

        NationalId = normalized;
        UpdatedAt = DateTime.UtcNow;
    }

    private static string? NormalizeNationalId(string? nationalId)
    {
        if (string.IsNullOrWhiteSpace(nationalId)) return null;
        var trimmed = nationalId.Trim();
        return trimmed.Length == 0 ? null : trimmed;
    }

    public void ChangePhoneNumber(PhoneNumber phoneNumber)
    {
        PhoneNumber = phoneNumber;
        UpdatedAt = DateTime.UtcNow;
        RaiseDomainEvent(new UserProfileUpdatedDomainEvent(Id));
    }

    /// <summary>
    /// What their profile says. Reception is never asked: everyone it adds is saved as a man, so
    /// the women's section of the gym, which it does pick, decides first.
    /// </summary>
    public Gender ProfileGender =>
        _gymMemberships.Any(m => m.Section == WomensSection) ? Gender.Female : Gender;

    public void ChangeGender(Gender gender)
    {
        Gender = gender;
        UpdatedAt = DateTime.UtcNow;
    }

    public void Activate()
    {
        Status = UserStatus.Active;
        UpdatedAt = DateTime.UtcNow;
    }

    public void Suspend()
    {
        Status = UserStatus.Suspended;
        UpdatedAt = DateTime.UtcNow;

        RaiseDomainEvent(new UserSuspendedDomainEvent(Id));
    }

    public void MarkDeleted()
    {
        Status = UserStatus.Deleted;
        UpdatedAt = DateTime.UtcNow;
    }

    public void UpdatePasswordHash(string passwordHash)
    {
        PasswordHash = passwordHash;
        UpdatedAt = DateTime.UtcNow;
    }

    /// <summary>They chose it themselves: at the first sign-in, in settings, or with an emailed code.</summary>
    public void ChooseOwnPassword(string passwordHash)
    {
        UpdatePasswordHash(passwordHash);
        OnFirstPassword = false;
    }

    public void AskForNewPassword() => OnFirstPassword = true;

    /// <summary>
    /// The desk gave the person a new first password: the old one, and every phone signed in with
    /// it, stop working.
    /// </summary>
    public void GiveFirstPassword(string passwordHash, Guid gymId, Guid givenBy)
    {
        UpdatePasswordHash(passwordHash);
        AskForNewPassword();
        RevokeAllRefreshTokens();
        RaiseDomainEvent(new FirstPasswordGivenDomainEvent(Id, gymId, givenBy));
    }

    /// <summary>For an account whose email was made up: the real one its person signs in with.</summary>
    public void SetSignInEmail(Email email)
    {
        Email = email;
        UpdatedAt = DateTime.UtcNow;
    }

    public Result LinkToGym(Guid gymId, UserRole role, string? section, string? memberNumber)
    {
        var allowed = MayJoin(gymId, role);
        if (allowed.IsFailure)
            return allowed;

        // Trainees must always have a MemberNumber so the trainee app's QR check-in
        // works. Non-trainee roles (Owner/Staff/Trainer) don't need one.
        if (role == UserRole.Trainee && string.IsNullOrWhiteSpace(memberNumber))
            return Result.Failure(Errors.UserErrors.TraineeMembershipMissingMemberNumber);

        var membership = GymMembership.Create(
            new GymMembershipDetails { GymId = gymId, Role = role, Section = section, MemberNumber = memberNumber },
            DateTime.UtcNow);
        _gymMemberships.Add(membership);
        UpdatedAt = DateTime.UtcNow;

        RaiseDomainEvent(new UserLinkedToGymDomainEvent(Id, gymId, role.ToString()));

        return Result.Success();
    }

    private Result MayJoin(Guid gymId, UserRole role)
    {
        if (_gymMemberships.Any(m => m.IsActiveAs(gymId, role)))
            return Result.Failure(Errors.UserErrors.AlreadyLinkedToGym);

        var current = IsSingleGymRole(role) ? _gymMemberships.Find(m => m.IsActive) : null;
        if (current is null)
            return Result.Success();

        return Result.Failure(current.GymId == gymId
            ? Errors.UserErrors.AlreadyInGymInAnotherRole
            : Errors.UserErrors.AlreadyActiveInAnotherGym);
    }

    /// <summary>
    /// The person no longer belongs to the gym in this role, so they are free to join another one.
    /// The old membership stays as history; joining again starts a new one.
    /// </summary>
    public void LeaveGym(Guid gymId, UserRole role)
    {
        foreach (var membership in _gymMemberships.Where(m => m.IsActiveAs(gymId, role)))
            membership.Deactivate();
        UpdatedAt = DateTime.UtcNow;
    }

    // One-Gym principal rule (CLAUDE.md Rule 11): Trainer/Trainee/GymStaff hold at
    // most one Active membership across ALL gyms — enforced in the DB by the filtered
    // unique index UX_user_gym_memberships_active_per_user. Mirror it here so callers
    // get a clean 409 instead of an unhandled 500 (DbUpdateException) at SaveChanges.
    // Owners scope across gyms via OwnerId, not memberships, so they are exempt.
    private static bool IsSingleGymRole(UserRole role) =>
        role is UserRole.Trainer or UserRole.Trainee or UserRole.GymStaff;

    public void AddRefreshToken(RefreshToken token)
    {
        _refreshTokens.Add(token);
    }

    public void RevokeAllRefreshTokens() => RevokeRefreshTokensExcept(null);

    public void RevokeRefreshTokensExcept(RefreshToken? kept)
    {
        foreach (var token in _refreshTokens.Where(t => t.IsActive && t != kept))
        {
            token.Revoke();
        }
    }

    public void RecordLogin()
    {
        RaiseDomainEvent(new UserLoggedInDomainEvent(Id));
    }

    public void LinkToOwner(Guid ownerId)
    {
        OwnerId = ownerId;
        UpdatedAt = DateTime.UtcNow;
    }

    public void UnlinkOwner()
    {
        OwnerId = null;
        UpdatedAt = DateTime.UtcNow;
    }
}
