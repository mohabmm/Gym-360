using GymApp.Common.Domain;

namespace GymApp.Modules.Gyms.IntegrationEvents;

/// <param name="PackageId">The same for the same row of the sheet, however often it is uploaded.</param>
public sealed record DataImportSessionPackageIntegrationEvent(
    Guid ImportJobId,
    int RowNumber,
    Guid GymId,
    string MemberNumber,
    string? TrainerMemberNumber,
    string PackageName,
    int TotalSessions,
    int RemainingSessions,
    decimal TotalPrice,
    string Currency,
    DateTime PurchasedAt,
    DateTime? ExpiresAt,
    Guid? PackageId = null) : IIntegrationEvent;
