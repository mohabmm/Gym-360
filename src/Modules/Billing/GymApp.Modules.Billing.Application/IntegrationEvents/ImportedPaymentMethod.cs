using GymApp.Common.Application.Text;
using GymApp.Modules.Billing.Domain.Enums;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>How a payment in the gym's old sheet was made, in the words Egyptian gyms write.</summary>
internal static class ImportedPaymentMethod
{
    // Parts of what is written, after SearchText.Fold and without spaces: "card" is in "Credit Card" and
    // "MasterCard". A phone wallet is money received online, though "Vodafone Cash" has "cash" in its name.
    private static readonly (PaymentMethod Method, string[] Words)[] Known =
    [
        (PaymentMethod.Card, ["card", "visa", "credit", "debit", "فيزا", "كارت", "كارد", "بطاقه", "كريدت"]),
        (PaymentMethod.BankTransfer, ["transfer", "instapay", "تحويل", "انستا"]),
        (PaymentMethod.Online,
            ["online", "اونلاين", "wallet", "محفظه", "vodafone", "فودافون", "orangecash", "اورنجكاش", "etisalatcash", "اتصالاتكاش"]),
    ];

    /// <summary>Cash when the sheet says nothing we know.</summary>
    public static PaymentMethod Read(string? written)
    {
        var text = SearchText.Fold(written).Replace(" ", string.Empty);
        return Known.FirstOrDefault(known => known.Words.Any(text.Contains), (PaymentMethod.Cash, [])).Method;
    }
}
