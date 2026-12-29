namespace GymApp.Modules.Billing.Domain.ValueObjects;

/// <summary>From a moment, included, to another, not included.</summary>
public sealed record MoneyPeriod(DateTime FromUtc, DateTime ToUtc);

/// <summary>What came into the till and what was handed back out of it, both as plain sums.</summary>
public sealed record MoneyMoved(decimal Received, decimal GivenBack);
