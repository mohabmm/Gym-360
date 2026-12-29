namespace GymApp.Modules.Billing.Domain.ValueObjects;

/// <summary>Why something about a sold package is put right, and who at the desk did it.</summary>
public sealed record PackageCorrection(string Reason, Guid StaffId);
