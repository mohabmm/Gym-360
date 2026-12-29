using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.Domain.Errors;

public static class GymErrors
{
    public static readonly Error NotFound = new("Gyms.NotFound", "The gym was not found.");
    public static readonly Error GymCodeAlreadyExists = new("Gyms.GymCodeAlreadyExists", "A gym with this code already exists.");
    public static readonly Error AlreadySuspended = new("Gyms.AlreadySuspended", "The gym is already suspended.");
    public static readonly Error AlreadyActive = new("Gyms.AlreadyActive", "The gym is already active.");
    public static readonly Error NotApproved = new("Gyms.NotApproved", "The gym is not in an active state.");
    public static readonly Error NotPendingApproval = new("Gyms.NotPendingApproval", "The gym is not pending approval.");
    public static readonly Error MemberAlreadyAdded = new("Gyms.MemberAlreadyAdded", "The member is already added to this gym.");
    public static readonly Error MemberNumberTaken = new("Gyms.MemberNumber.AlreadyExists", "Another member of this gym already has this member number.");
    public static readonly Error MemberNotFound = new("Gyms.MemberNotFound", "The member was not found in this gym.");
    // Editing a member's phone answers with the same codes as adding a member (the Identity
    // module's User.* codes), so the apps handle both screens the same way: 400 and 409.
    public static readonly Error MemberPhoneInvalid = new("User.InvalidPhoneNumber", "The provided phone number is not valid.");
    public static readonly Error MemberPhoneTaken = new("User.Phone.AlreadyExists", "Another account already uses this phone number.");
    public static readonly Error TrainerAlreadyAdded = new("Gyms.TrainerAlreadyAdded", "The trainer is already added to this gym.");
    public static readonly Error TrainerNotFound = new("Gyms.TrainerNotFound", "The trainer was not found in this gym.");
    public static readonly Error ClassFull = new("Gyms.ClassFull", "The class is full and waitlist is not enabled.");
    public static readonly Error ClassNotFound = new("Gyms.ClassNotFound", "The class was not found or is not active.");
    public static readonly Error AnnouncementNotFound = new("Gyms.AnnouncementNotFound", "The announcement was not found.");
    public static readonly Error ClassAlreadyBooked = new("Gyms.ClassAlreadyBooked", "You are already booked into this class.");
    public static readonly Error BookingNotFound = new("Gyms.BookingNotFound", "The booking was not found.");
    public static readonly Error InvalidCheckIn = new("Gyms.InvalidCheckIn", "The check-in is invalid.");
    public static readonly Error GymTerminated = new("Gyms.GymTerminated", "The gym has been terminated.");
    public static readonly Error DuplicateCheckIn = new("Gyms.DuplicateCheckIn", "A check-in already exists for this member today.");
    public static readonly Error TrainerRateNotFound = new("Gyms.TrainerRateNotFound", "No rate has been configured for this trainer at this gym.");
    public static readonly Error InvalidRate = new("Gyms.InvalidRate", "The rate must be between 0 and 10,000 EGP.");

    public static readonly Error DataImportJobNotFound = new("Gyms.DataImportJobNotFound", "The data import job was not found.");
    public static readonly Error DataImportReportGone = new("Gyms.DataImportReportNotFound", "The error file is no longer kept on the server. Upload a sheet with only the rows that failed to get a new one.");
    public static readonly Error DataImportInvalidTransition = new("Gyms.DataImportInvalidTransition", "The import job cannot transition to the requested state.");
    public static readonly Error DataImportInvalidFile = new("Gyms.DataImportInvalidFile", "The uploaded file is empty or not a supported format.");
    public static readonly Error DataImportFileTooLarge = new("Gyms.DataImportFileTooLarge", "The uploaded file exceeds the maximum size of 10 MB.");

    public static readonly Error KioskPinCurrentRequired = new("Gyms.KioskPinCurrentRequired", "The current kiosk PIN is required to change or remove it.");
    public static readonly Error KioskPinCurrentIncorrect = new("Gyms.KioskPinCurrentIncorrect", "The current kiosk PIN is incorrect.");
    public static readonly Error KioskPinNotSet = new("Gyms.KioskPinNotSet", "No kiosk PIN is set for this gym.");

    public static readonly Error MemberAlreadyFrozen = new("Gyms.MemberAlreadyFrozen", "The member's membership is already frozen.");
    public static readonly Error MemberNotFrozen = new("Gyms.MemberNotFrozen", "The member's membership is not frozen.");
    public static readonly Error MemberFrozen = new("Gyms.MemberFrozen", "The member's membership is frozen and cannot check in.");
    public static readonly Error MemberNotOnRoster = new(
        "Gyms.MemberNotOnRoster",
        "This person is not a member of this gym any more. Add them again from Members to check them in.");
    public static readonly Error TrainerRequestNotFound = new("Gyms.TrainerRequestNotFound", "No trainer request was found for this trainer at this gym.");
    public static readonly Error TrainerAlreadyApproved = new("Gyms.TrainerAlreadyApproved", "The trainer has already been approved.");
    public static readonly Error TrainerAlreadyRejected = new("Gyms.TrainerAlreadyRejected", "The trainer request has already been rejected.");

    // Somebody stops working at the gym. The suffixes give 403 and 409 (ErrorStatusCodeMapper).
    public static readonly Error StaffNotFound = new("Gyms.StaffNotFound", "This person does not work at the gym.");
    public static readonly Error CannotLetGo = new("Gyms.CannotLetGo.Forbidden", "Only the owner can do this for a manager, and nobody can for the owner.");
    public static readonly Error CannotLetGoOfYourself = new("Gyms.CannotLetGoOfYourself.Forbidden", "You cannot do this for yourself. Ask the owner.");
    public static readonly Error NextCoachNotInGym = new("Gyms.NextCoachNotInGym", "The coach picked for the clients does not work at the gym.");
    public static readonly Error ClientsNeedACoach = new("Gyms.ClientsNeedACoach.Conflict", "This coach has clients with sessions left. Pick who goes on with them.");
}
