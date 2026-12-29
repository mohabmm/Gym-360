using GymApp.Common.Domain;

namespace GymApp.Modules.Identity.Domain.Errors;

public static class UserErrors
{
    public static Error NotFound(Guid id) => new("User.NotFound", $"User with ID '{id}' was not found.");

    public static readonly Error EmailAlreadyExists = new("User.EmailAlreadyExists", "A user with this email already exists.");
    public static readonly Error InvalidCredentials = new("User.InvalidCredentials", "The provided credentials are invalid.");

    /// <summary>Answered with 429. Apps say it in the person's language with the minutes from <c>meta</c>.</summary>
    public static Error TooManyTries(TimeSpan wait)
    {
        var minutes = Math.Max(1, (int)Math.Ceiling(wait.TotalMinutes));
        return new(
            "User.TooManyTries",
            $"Too many wrong tries. Wait {minutes} {(minutes == 1 ? "minute" : "minutes")} and try again.",
            new { waitMinutes = minutes });
    }

    public static readonly Error EmailNotVerified = new("User.EmailNotVerified", "Email address has not been verified.");
    public static readonly Error AccountSuspended = new("User.AccountSuspended", "This account has been suspended.");
    public static readonly Error AccountDeleted = new("User.AccountDeleted", "This account has been deleted.");
    // The ".Forbidden" suffix maps to HTTP 403 (ErrorStatusCodeMapper), like AccountSuspended.
    public static readonly Error RemovedFromGym = new(
        "User.RemovedFromGym.Forbidden",
        "Your account is no longer part of this gym. Ask the gym to add you again.");
    public static readonly Error InvalidOtp = new("User.InvalidOtp", "The provided OTP code is invalid.");
    public static readonly Error OtpExpired = new("User.OtpExpired", "The OTP code has expired.");
    public static readonly Error OtpRateLimitExceeded = new("User.OtpRateLimitExceeded", "Too many OTP requests. Please try again later.");
    public static readonly Error RefreshTokenExpired = new("User.RefreshTokenExpired", "The refresh token has expired.");
    public static readonly Error RefreshTokenRevoked = new("User.RefreshTokenRevoked", "The refresh token has been revoked.");
    public static readonly Error WeakPassword = new("User.WeakPassword", "The password does not meet minimum strength requirements.");
    public static readonly Error PasswordNotChanged = new("User.PasswordNotChanged", "This is the password you already have. Choose another one.");
    public static readonly Error PasswordIsTheSharedOne = new("User.PasswordIsTheSharedOne", "This is the first password everybody starts with. Choose one only you know.");
    public static readonly Error InvalidEmail = new("User.InvalidEmail", "The provided email address is not valid.");
    public static readonly Error SignInEmailMissing = new("User.SignInEmailMissing", "This person has no email to sign in with yet. Send their email with the request.");
    public static readonly Error InvalidPhoneNumber = new("User.InvalidPhoneNumber", "The provided phone number is not valid.");
    public static readonly Error UnderMinimumAge = new("User.UnderMinimumAge", "User does not meet the minimum age requirement.");
    public static readonly Error AlreadyLinkedToGym = new("User.AlreadyLinkedToGym", "User is already linked to this gym with the specified role.");
    public static readonly Error AlreadyInGymInAnotherRole = new("User.AlreadyInGymInAnotherRole.Conflict", "This person already belongs to this gym in another role.");
    public static readonly Error TraineeMustUseStaffCreate = new("User.TraineeMustUseStaffCreate",
        "Trainees cannot self-link by gym code; staff must register them via /identity/users/staff-create so a MemberNumber is allocated.");
    public static readonly Error MustBeAddedByGym = new("User.MustBeAddedByGym.Forbidden", "Coaches, staff and owners are added by the gym, not with its code.");
    public static readonly Error AlreadyStaffHere = new(
        "User.StaffHere.AlreadyExists",
        "This email belongs to somebody who already works at this gym. They are on the staff list.");
    public static readonly Error RegisteredCoachNotFound = new(
        "User.RegisteredCoachNotFound", "No coach signed up with this phone or email.");
    public static readonly Error AlreadyActiveInAnotherGym = new(
        "User.AlreadyActiveInAnotherGym",
        "This person already has an active membership at another gym. Trainers, trainees and staff can belong to only one gym at a time (One-Gym rule) — offboard them from the other gym first.");
    public static readonly Error TraineeMembershipMissingMemberNumber = new(
        "User.TraineeMembershipMissingMemberNumber",
        "Trainee gym memberships must be created with a non-empty MemberNumber. Register the user via IGymMemberDirectory.RegisterAsync to obtain one.");
    public static readonly Error EmailReservedForOtherRole = new(
        "User.EmailReservedForOtherRole",
        "An account with this email already exists with another role (e.g. owner, admin, trainer). Use a different email/phone.");
    public static readonly Error PhoneReservedForOtherRole = new(
        "User.PhoneReservedForOtherRole",
        "An account with this phone already exists with another role (e.g. owner, admin, trainer). Use a different email/phone.");

    // Codes carry a literal dot before "AlreadyExists" so ErrorStatusCodeMapper maps
    // them to HTTP 409 Conflict (the ".AlreadyExists" suffix rule). Surfaced when staff
    // try to create a NEW member whose phone/email already belongs to an existing trainee
    // — they must re-link that member via "Add existing member" instead of silently
    // overwriting another person's identity (the silent-reuse bug).
    public static readonly Error MemberPhoneAlreadyExists = new(
        "User.Phone.AlreadyExists",
        "A member with this phone number is already registered. Use \"Add existing member\" to link them to your gym.");
    // Same code (and so the same 409) as MemberPhoneAlreadyExists, worded for an edit: someone
    // tried to change a phone to a number that already belongs to another account.
    public static readonly Error PhoneUsedByAnotherAccount = new(
        "User.Phone.AlreadyExists",
        "Another account already uses this phone number.");
    public static readonly Error MemberEmailAlreadyExists = new(
        "User.Email.AlreadyExists",
        "A member with this email is already registered. Use \"Add existing member\" to link them to your gym.");
}
