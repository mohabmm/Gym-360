using GymApp.Common.Application.Text;
using GymApp.Modules.Billing.Domain.Enums;

namespace GymApp.Modules.Billing.Application.IntegrationEvents;

/// <summary>How a payment in the gym's old sheet was made, in the words Egyptian gyms write.</summary>
internal static class ImportedPaymentMethod
{
    // As written after SearchText.Fold, without spaces.
    private static readonly Dictionary<string, PaymentMethod> Known = new()
    {
        ["card"] = PaymentMethod.Card, ["visa"] = PaymentMethod.Card, ["فيزا"] = PaymentMethod.Card, ["كارت"] = PaymentMethod.Card,
        ["online"] = PaymentMethod.Online,
        ["banktransfer"] = PaymentMethod.BankTransfer, ["instapay"] = PaymentMethod.BankTransfer, ["انستاباي"] = PaymentMethod.BankTransfer,
        ["تحويل"] = PaymentMethod.BankTransfer, ["تحويلبنكي"] = PaymentMethod.BankTransfer,
    };

    /// <summary>Cash when the sheet says nothing we know.</summary>
    public static PaymentMethod Read(string? written) =>
        Known.GetValueOrDefault(SearchText.Fold(written).Replace(" ", string.Empty), PaymentMethod.Cash);
}
