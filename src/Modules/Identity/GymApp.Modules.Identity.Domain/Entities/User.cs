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

    /// <summary>When they last typed their password. Null: not since this is kept.</summary>
    public DateTime? LastLoginAt { get; private set; }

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
            NationalId = NationalIdNumber.Read(details.NationalId),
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
    /// Fills the National ID only when none is on file, so an import run again never replaces one
    /// that is already there.
    /// </summary>
    public void SetNationalId(string? nationalId)
    {
        var typed = NationalIdNumber.Read(nationalId);
        if (typed is null || !string.IsNullOrWhiteSpace(NationalId)) return;

        NationalId = typed;
        UpdatedAt = DateTime.UtcNow;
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

    /// <summary>
    /// A deleted account lets go of its phone and email, so the same person can be given a new one.
    /// Nobody can sign in with what is put in their place.
    /// </summary>
    public void GiveUpContacts()
    {
        if (Status != UserStatus.Deleted)
            throw new InvalidOperationException("Only a deleted account gives up its phone and email.");

        var number = BitConverter.ToUInt64(Id.ToByteArray()) % 10_000_000_000;
        Email = Email.Create($"deleted-{Id:N}@gymapp.local").Value;
        PhoneNumber = PhoneNumber.Create($"+998{number:D10}").Value;
        UpdatedAt = DateTime.UtcNow;
    }

    public void UpdatePasswordHash(string passwordHash)
    {
        PasswordHash = passwordHash;
        UpdatedAt = DateTime.UtcNow;
    }

    /// <summary>
    /// Made for them today by the desk, and never signed in to. Needs the refresh tokens loaded: every
    /// sign-in leaves one.
    /// </summary>
    public bool IsNewAndNeverUsed(DateTime utcNow) =>
        OnFirstPassword && _refreshTokens.Count == 0 && CreatedAt > utcNow.AddDays(-1);

    /// <summary>They chose it themselves: at the first sign-in, in settings, or with an emailed code.</summary>
    public void ChooseOwnPassword(string passwordHash)
    {
        UpdatePasswordHash(passwordHash);
        OnFirstPassword = false;
    }

    public void AskForNewPassword() => OnFirstPassword = true;

    /// <summary>
    /// Somebody gave the person a new first password: the old one, and every phone signed in with
    /// it, stop working.
    /// </summary>
    public void GiveFirstPassword(GivenPassword given)
    {
        UpdatePasswordHash(given.Hash);
        AskForNewPassword();
        RevokeAllRefreshTokens();
        RaiseDomainEvent(new FirstPasswordGivenDomainEvent(Id, given.GymId, given.GivenBy));
    }

    /// <summary>For an account whose email was made up: the real one its person signs in with.</summary>
    public void SetSignInEmail(Email email)
    {
        Email = email;
        UpdatedAt = DateTime.UtcNow;
    }

    public Result LinkToGym(GymMembershipDetails joining)
    {
        var allowed = MayJoin(joining);
        if (allowed.IsFailure)
            return allowed;

        // Trainees must always have a MemberNumber so the trainee app's QR check-in
        // works. Non-trainee roles (Owner/Staff/Trainer) don't need one.
        if (joining.Role == UserRole.Trainee && string.IsNullOrWhiteSpace(joining.MemberNumber))
            return Result.Failure(Errors.UserErrors.TraineeMembershipMissingMemberNumber);

        _gymMemberships.Add(GymMembership.Create(joining, DateTime.UtcNow));
        UpdatedAt = DateTime.UtcNow;

        RaiseDomainEvent(new UserLinkedToGymDomainEvent(Id, joining.GymId, joining.Role.ToString()));

        return Result.Success();
    }

    private Result MayJoin(GymMembershipDetails joining)
    {
        if (_gymMemberships.Any(m => m.IsActiveAs(joining.GymId, joining.Role)))
            return Result.Failure(Errors.UserErrors.AlreadyLinkedToGym);

        var current = IsSingleGymRole(joining.Role) ? _gymMemberships.Find(m => m.IsActive) : null;
        if (current is null)
            return Result.Success();

        return Result.Failure(current.GymId == joining.GymId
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

    /// <summary>
    /// They stop working at the gym: the job there ends and every phone is signed out. False when there
    /// was nothing to end: they left before, or came back after <paramref name="leftAtUtc"/>.
    /// </summary>
    public bool EndJobAt(Guid gymId, DateTime leftAtUtc, IReadOnlyCollection<UserRole> roles)
    {
        var jobs = _gymMemberships
            .Where(m => m.IsActiveAt(gymId) && roles.Contains(m.Role) && m.JoinedAt <= leftAtUtc)
            .ToList();
        if (jobs.Count == 0)
            return false;

        jobs.ForEach(m => m.Deactivate());
        RevokeAllRefreshTokens();
        UpdatedAt = DateTime.UtcNow;
        return true;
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
        LastLoginAt = DateTime.UtcNow;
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
