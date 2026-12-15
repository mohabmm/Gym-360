namespace GymApp.Modules.Identity.Application.DTOs;

/// <summary>
/// The caller's personal data, grouped by module, returned inline so the
/// app can save or share it as a JSON file.
/// </summary>
public sealed record DataExportResponse(IReadOnlyDictionary<string, object> Data, DateTime GeneratedAt);
