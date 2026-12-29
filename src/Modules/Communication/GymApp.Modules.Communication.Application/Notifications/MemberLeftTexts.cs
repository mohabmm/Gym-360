using GymApp.Modules.Communication.Domain.ValueObjects;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>A member deleted the account from the app: what the desk and the coach read.</summary>
internal static class MemberLeftTexts
{
    /// <param name="left">What was left, like «3 حصص مع كابتن كريم», in both languages. Null when nothing was.</param>
    public static NotificationText ForDesk(string memberName, (string Ar, string En)? left) => new(
        $"حساب اتمسح: {memberName}",
        left is { } some
            ? $"الحساب اتمسح من جوه التطبيق وكان باقي {some.Ar}. محتاجة مكالمة من الاستقبال."
            : "الحساب اتمسح من جوه التطبيق، ومفيش حصص باقية.",
        $"Account deleted: {memberName}",
        left is { } rest
            ? $"The account was deleted from the app with {rest.En} left. It needs a call from reception."
            : "The account was deleted from the app. No sessions were left.");

    /// <summary>All sessions were taken, and part of the price was not paid.</summary>
    public static NotificationText ForDeskWhenMoneyIsOwed(string memberName) => new(
        $"حساب اتمسح: {memberName}",
        "الحساب اتمسح من جوه التطبيق. مفيش حصص باقية، بس لسه في فلوس ما اتدفعتش. محتاجة مكالمة من الاستقبال.",
        $"Account deleted: {memberName}",
        "The account was deleted from the app. No sessions were left, but money is still owed. It needs a call from reception.");

    public static NotificationText ForCoach(string memberName) => new(
        $"حساب اتمسح: {memberName}",
        "الحساب اتمسح من جوه التطبيق، فمش هيظهر في قايمة عملاءك. الاستقبال عنده خبر.",
        $"Account deleted: {memberName}",
        "The account was deleted from the app, so it is no longer in your clients. Reception knows.");
}
