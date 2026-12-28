using GymApp.Common.Application.Time;

namespace GymApp.Modules.Billing.Application.Services;

/// <summary>The number on a payment's receipt: the gym's own day it was taken, and a short unique part.</summary>
internal static class ReceiptNumber
{
    public static string New(DateTime utcNow) =>
        $"RCP-{GymCalendar.LocalDate(utcNow):yyyyMMdd}-{Guid.NewGuid().ToString()[..8].ToUpper()}";
}
