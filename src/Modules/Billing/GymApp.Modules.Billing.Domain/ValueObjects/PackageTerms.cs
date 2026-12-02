namespace GymApp.Modules.Billing.Domain.ValueObjects;

/// <summary>What a PT package offers: its name, sessions, prices and how long it stays valid.</summary>
public sealed record PackageTerms(
    string Name,
    int SessionCount,
    Money PricePerSession,
    Money TotalPrice,
    int? ValidityDays);
