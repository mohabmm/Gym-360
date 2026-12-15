using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Application.Commands.PackageTemplates;

/// <summary>
/// Works out a package's per-session and total prices. Staff type the total
/// they charge, so when it is sent it is kept exactly and the per-session
/// price is derived from it; otherwise the total is per-session × sessions.
/// </summary>
internal static class PackagePricing
{
    public static (Money PricePerSession, Money TotalPrice) From(
        int sessionCount, decimal pricePerSession, decimal? totalPrice)
    {
        if (totalPrice is { } total && sessionCount > 0)
        {
            var total2 = decimal.Round(total, 2, MidpointRounding.AwayFromZero);
            var perSession = decimal.Round(total2 / sessionCount, 2, MidpointRounding.AwayFromZero);
            return (Money.Create(perSession), Money.Create(total2));
        }

        return (Money.Create(pricePerSession), Money.Create(pricePerSession * sessionCount));
    }
}
