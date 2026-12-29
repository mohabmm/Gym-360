using GymApp.Common.Domain;

namespace GymApp.Modules.Billing.Domain.Errors;

public static class BillingErrors
{
    public static readonly Error PaymentNotFound = new(
        "Billing.PaymentNotFound", "The specified payment was not found.");

    public static readonly Error PlanNotFound = new(
        "Billing.PlanNotFound", "The specified membership plan was not found.");

    public static readonly Error PackageNotFound = new(
        "Billing.PackageNotFound", "The specified session package was not found.");

    public static readonly Error TemplateNotFound = new(
        "Billing.TemplateNotFound", "The specified session package template was not found.");

    public static readonly Error TemplateWasSold = new(
        "Billing.TemplateSold.Conflict", "Members already bought this package. Hide it instead.");

    public static readonly Error FeatureNotFound = new(
        "Billing.FeatureNotFound", "The specified feature was not found.");

    public static readonly Error PaymentAlreadyVoided = new(
        "Billing.PaymentAlreadyVoided", "The payment has already been voided.");

    public static readonly Error PaidMoreThanOwed = new(
        "Billing.PaidMoreThanOwed", "This is more than what is still owed for this package.");

    /// <summary>The page showed another sum as paid: someone wrote money down since, or its own first try got through.</summary>
    public static readonly Error PackageMoneyChanged = new(
        "Billing.PackageMoney.Conflict", "The money of this package changed since you opened it. Look at it again first.");

    public static readonly Error NothingLeftToCancel = new(
        "Billing.NothingLeftToCancel", "All sessions of this package were taken: there is nothing left to cancel.");

    public static readonly Error PackageAlreadyCancelled = new(
        "Billing.PackageCancelled.Conflict", "What was left of this package is already cancelled.");

    public static readonly Error PackageNotCancelled = new(
        "Billing.PackageNotCancelled", "Money is given back for a package that was cancelled. Cancel what is left of it first.");

    /// <summary>The page showed another number of sessions left: one was recorded or taken back since.</summary>
    public static readonly Error PackageSessionsChanged = new(
        "Billing.PackageSessions.Conflict", "The sessions of this package changed since you opened it. Look at it again first.");

    public static readonly Error SessionUnderReview = new(
        "Billing.SessionUnderReview.Conflict", "The member objected to a session of this package. Answer that first.");

    public static readonly Error GivenBackMoreThanPaid = new(
        "Billing.GivenBackMoreThanPaid", "This is more than what the member paid for this package.");

    public static readonly Error MoneyAlreadyGivenBack = new(
        "Billing.MoneyGivenBack.Conflict", "Part of this money was already given back to the member. Correct what was given back first.");

    public static readonly Error PriceBelowPaid = new(
        "Billing.PriceBelowPaid", "More than this price is written down as paid. Correct the payment first.");

    public static readonly Error TrialHasNoPrice = new(
        "Billing.TrialHasNoPrice", "A free trial has no price. Cancel it and sell a package instead.");

    public static readonly Error CoachAlreadyAssigned = new(
        "Billing.Coach.AlreadyExists",
        "This member already has a coach with sessions left. Assign a new coach after those sessions are used.");

    /// <summary>The code the staff apps already explain in the desk's language when a check-in is refused for it.</summary>
    public static readonly Error MemberDeletedAccount = new(
        "Billing.MemberDeletedAccount.Conflict",
        "This member deleted their account, so they cannot open what is sold to them. Add them again as a new member first.");
    public static readonly Error MemberNotInGym = new(
        "Gyms.MemberNotOnRoster",
        "This person is not a member of this gym any more. Add them again from Members first.");

    public static readonly Error CoachNotInGym = new(
        "Billing.CoachNotInGym", "This coach is not at the gym any more. Pick another coach.");

    public static readonly Error InvalidPaymentMethod = new(
        "Billing.InvalidPaymentMethod", "Invalid payment method.");

    public static readonly Error InvalidPurpose = new(
        "Billing.InvalidPurpose", "Invalid payment purpose.");

    public static readonly Error TrialAlreadyUsed = new(
        "Billing.Trial.AlreadyExists", "This trainee already had a free trial.");

    public static readonly Error TrialRecapNotATrial = new(
        "Billing.TrialRecap.NotATrial", "A recap can only be sent for a free trial package.");

    public static readonly Error TrialRecapForbidden = new(
        "Billing.TrialRecap.Forbidden", "Only the trial's coach can send its recap.");

    public static readonly Error TrialRecapInvalidNote = new(
        "Billing.TrialRecap.InvalidNote", "The recap note is required and must be at most 500 characters.");

    public static readonly Error TrialRecapInvalidSessions = new(
        "Billing.TrialRecap.InvalidSessions", "Recommended sessions must be between 1 and 1000.");

    public static readonly Error TrialRecapNotFound = new(
        "Billing.TrialRecapNotFound", "No trial recap has been sent yet.");

    public static readonly Error PackageInterestNotFound = new(
        "Billing.PackageInterestNotFound", "The specified package interest was not found.");

    public static readonly Error PackageInterestTemplateUnavailable = new(
        "Billing.PackageInterest.TemplateUnavailable", "This package is not offered by the gym right now.");

    public static readonly Error PackageInterestNotOpen = new(
        "Billing.PackageInterest.NotOpen", "This lead is already closed.");

    public static readonly Error PackageExhausted = new(
        "Billing.PackageExhausted", "The session package has no remaining sessions.");

    public static readonly Error PackageExpired = new(
        "Billing.PackageExpired", "The session package has expired.");

    public static readonly Error SubscriptionNotFound = new(
        "Billing.SubscriptionNotFound", "The specified gym subscription was not found.");

    public static readonly Error GymAlreadySubscribed = new(
        "Billing.GymAlreadySubscribed", "The gym already has an active subscription.");

    public static readonly Error PlanNotActive = new(
        "Billing.PlanNotActive", "The specified plan is not active.");

    public static readonly Error PlanNotPublic = new(
        "Billing.PlanNotPublic", "The specified plan is not publicly available.");

    public static readonly Error FeatureCodeAlreadyExists = new(
        "Billing.FeatureCodeAlreadyExists", "A feature with this code already exists.");

    public static readonly Error PlanCodeAlreadyExists = new(
        "Billing.PlanCodeAlreadyExists", "A subscription plan with this code already exists.");

    public static readonly Error OverrideAlreadyExists = new(
        "Billing.OverrideAlreadyExists", "A feature override already exists for this gym and feature.");

    public static readonly Error CannotDeletePlanWithActiveSubscriptions = new(
        "Billing.CannotDeletePlanWithActiveSubscriptions",
        "Cannot delete a plan that has active subscriptions.");
}
