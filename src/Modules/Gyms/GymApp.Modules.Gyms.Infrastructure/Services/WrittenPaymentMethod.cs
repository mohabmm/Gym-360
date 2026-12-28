using GymApp.Common.Application.Text;

namespace GymApp.Modules.Gyms.Infrastructure.Services;

/// <summary>How a payment in the gym's old sheet was made, in the words Egyptian gyms write.</summary>
internal static class WrittenPaymentMethod
{
    // Parts of what is written, after SearchText.Fold and without spaces: "card" is in "Credit Card" and
    // "MasterCard". A phone wallet is money received online, though "Vodafone Cash" has "cash" in its name;
    // InstaPay is with the wallets, as it is where the desk records a payment.
    private static readonly (string Method, string[] Words)[] Known =
    [
        ("Card", ["card", "visa", "credit", "debit", "فيزا", "كارت", "كارد", "بطاقه", "كريدت"]),
        ("Online",
            ["online", "اونلاين", "wallet", "محفظه", "instapay", "انستا", "vodafone", "فودافون", "orangecash", "اورنجكاش", "etisalatcash", "اتصالاتكاش"]),
        ("BankTransfer", ["transfer", "bank", "تحويل", "بنك"]),
        ("Cash", ["cash", "كاش", "نقد"]),
    ];

    /// <summary>The server's word for it; null when it is not one we know, so the gym is told instead of finding it as cash.</summary>
    public static string? Read(string written)
    {
        var text = string.Concat(SearchText.Fold(written).Where(char.IsLetter));
        return Known.FirstOrDefault(known => known.Words.Any(text.Contains)).Method;
    }
}
