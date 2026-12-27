namespace GymApp.Modules.Billing.Application.Commands;

/// <summary>
/// The largest sums the desk can enter. Nobody pays these: they catch a phone number typed into the price,
/// which did not fit the column and ended in "something went wrong".
/// </summary>
internal static class MoneyLimits
{
    public const decimal MaxPrice = 10_000_000m;

    /// <summary>With <see cref="MaxSessions"/> the whole package still fits its column.</summary>
    public const decimal MaxPricePerSession = 50_000m;

    public const int MaxSessions = 1000;
}
