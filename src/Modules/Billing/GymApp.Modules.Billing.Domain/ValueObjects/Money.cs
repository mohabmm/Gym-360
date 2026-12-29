namespace GymApp.Modules.Billing.Domain.ValueObjects;

public sealed record Money
{
    public decimal Amount { get; }
    public string Currency { get; }

    private Money(decimal amount, string currency)
    {
        Amount = amount;
        Currency = currency;
    }

    public static Money Create(decimal amount, string currency = "EGP")
    {
        if (amount < 0)
            throw new ArgumentException("Amount cannot be negative.", nameof(amount));

        if (string.IsNullOrWhiteSpace(currency))
            throw new ArgumentException("Currency is required.", nameof(currency));

        return new Money(amount, currency);
    }

    /// <summary>The same money going the other way: given back.</summary>
    public Money Reversed() => new(-Amount, Currency);

    public static Money Zero(string currency = "EGP") => new(0, currency);
}
