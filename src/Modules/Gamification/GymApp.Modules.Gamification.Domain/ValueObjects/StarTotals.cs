namespace GymApp.Modules.Gamification.Domain.ValueObjects;

/// <summary>A coach's ratings added up.</summary>
public sealed record StarTotals(int Ratings, int Stars)
{
    public static readonly StarTotals None = new(0, 0);

    /// <summary>The average once one more member has rated.</summary>
    public decimal AverageWith(int stars) => Math.Round((Stars + stars) / (decimal)(Ratings + 1), 2);
}
