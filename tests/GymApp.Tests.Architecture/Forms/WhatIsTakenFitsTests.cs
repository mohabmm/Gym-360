using FluentAssertions;
using GymApp.Tests.Architecture.Wiring;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata;

namespace GymApp.Tests.Architecture.Forms;

/// <summary>
/// A text longer than its column, or a price with a phone number typed into it, used to pass the rules and
/// break at the database: "something went wrong", and nothing saved. What the rules take must fit its column.
/// </summary>
public class WhatIsTakenFitsTests : BaseTest
{
    [Theory]
    // The desk
    [InlineData("Gyms.UpdateMemberCommand", "Name", "users.first_name")]
    [InlineData("Gyms.AddMemberCommand", "MemberNumber", "gym_members.MemberNumber")]
    [InlineData("Gyms.AddMemberCommand", "Section", "gym_members.Section")]
    [InlineData("Gyms.AddMemberNoteCommand", "Content", "member_notes.Content")]
    [InlineData("Gyms.SaveMemberOnboardingCommand", "Injuries", "member_onboardings.Injuries")]
    [InlineData("Billing.VoidPaymentCommand", "Reason", "payments.VoidReason")]
    [InlineData("Billing.CreatePackageTemplateCommand", "Name", "session_package_templates.Name")]
    [InlineData("Billing.UpdatePackageTemplateCommand", "Name", "session_package_templates.Name")]
    [InlineData("Billing.CreateMembershipPlanCommand", "Name", "membership_plans.Name")]
    [InlineData("Billing.UpdateMembershipPlanCommand", "Name", "membership_plans.Name")]
    [InlineData("Identity.CreateMemberByStaffCommand", "LastName", "users.last_name")]
    // The gym's own page and news
    [InlineData("Gyms.UpdateGymCommand", "Name", "gyms.Name")]
    [InlineData("Gyms.UpdateGymCommand", "Address.City", "gyms.Address_City")]
    [InlineData("Gyms.UpdateGymCommand", "Contact.Phone", "gyms.Contact_Phone")]
    [InlineData("Gyms.UpdateGymCommand", "Contact.Email", "gyms.Contact_Email")]
    [InlineData("Gyms.UpdateGymCommand", "Contact.Website", "gyms.Contact_Website")]
    [InlineData("Gyms.RegisterGymCommand", "Contact.Email", "gyms.Contact_Email")]
    [InlineData("Gyms.RegisterGymCommand", "Contact.Website", "gyms.Contact_Website")]
    [InlineData("Gyms.CreateAnnouncementCommand", "Title", "announcements.Title")]
    [InlineData("Gyms.CreateAnnouncementCommand", "ImageUrl", "announcements.ImageUrl")]
    // Coaches
    [InlineData("Training.CreateWorkoutCommand", "NameAr", "workouts.NameAr")]
    [InlineData("Training.CreateWorkoutCommand", "Exercises.0.Notes", "workout_exercises.Notes")]
    [InlineData("Training.UpdateWorkoutCommand", "NameAr", "workouts.NameAr")]
    [InlineData("Training.UpdateWorkoutCommand", "Exercises.0.Reps", "workout_exercises.Reps")]
    [InlineData("Training.UpdateWorkoutCommand", "Exercises.0.Notes", "workout_exercises.Notes")]
    [InlineData("Training.CreateProgramCommand", "NameAr", "programs.NameAr")]
    [InlineData("Training.CreateProgramCommand", "Weeks.0.Theme", "program_weeks.Theme")]
    [InlineData("Training.LogWorkoutCommand", "Sets.0.Notes", "log_sets.Notes")]
    [InlineData("Scheduling.LogSessionExercisesCommand", "Items.0.ExerciseName", "session_exercise_logs.ExerciseName")]
    [InlineData("Scheduling.LogSessionExercisesCommand", "Items.0.Notes", "session_exercise_logs.Notes")]
    [InlineData("Scheduling.LogTrainerSessionCommand", "NextSessionFocus", "session_trainer_logs.NextSessionFocus")]
    [InlineData("Scheduling.QuickLogSessionCommand", "Notes", "sessions.Focus")]
    // Members
    [InlineData("Scheduling.LogMemberSessionCommand", "Discomfort", "session_member_logs.Discomfort")]
    [InlineData("Scheduling.RespondToSessionCommand", "Reason", "sessions.DisputeReason")]
    [InlineData("Communication.SendMessageCommand", "Content", "messages.Content")]
    [InlineData("Communication.SendMessageCommand", "MediaUrl", "messages.MediaUrl")]
    [InlineData("Identity.RecordConsentCommand", "ConsentText", "user_consents.consent_text")]
    [InlineData("Gamification.SubmitTrainerRatingCommand", "Comment", "trainer_ratings.Comment")]
    // Our own admin site
    [InlineData("Identity.UpdateAdminUserCommand", "FirstName", "users.first_name")]
    [InlineData("Identity.UpdateAdminUserCommand", "LastName", "users.last_name")]
    [InlineData("Billing.CreatePlanCommand", "Name", "subscription_plans.Name")]
    [InlineData("Billing.CreatePlanCommand", "Description", "subscription_plans.Description")]
    [InlineData("Billing.UpdatePlanCommand", "Name", "subscription_plans.Name")]
    [InlineData("Billing.UpdatePlanCommand", "Description", "subscription_plans.Description")]
    [InlineData("Billing.CreateFeatureCommand", "Code", "features.Code")]
    [InlineData("Billing.CreateFeatureCommand", "Name", "features.Name")]
    [InlineData("Billing.CreateFeatureCommand", "Description", "features.Description")]
    [InlineData("Billing.CreateFeatureCommand", "Category", "features.Category")]
    [InlineData("Billing.UpdateFeatureCommand", "Name", "features.Name")]
    [InlineData("Billing.UpdateFeatureCommand", "Description", "features.Description")]
    [InlineData("Billing.UpdateFeatureCommand", "Category", "features.Category")]
    public void A_text_that_is_taken_fits(string command, string answer, string column) =>
        Probe(command).LongestTaken(answer).Should().BeLessThanOrEqualTo(Column(column).GetMaxLength()!.Value);

    [Theory]
    [InlineData("Billing.RecordPaymentCommand", "Amount", "payments.amount")]
    [InlineData("Billing.QuickAssignSessionPackageCommand", "TotalPrice", "session_packages.total_price_amount")]
    [InlineData("Billing.CreatePackageTemplateCommand", "TotalPrice", "session_package_templates.total_price_amount")]
    [InlineData("Billing.UpdatePackageTemplateCommand", "TotalPrice", "session_package_templates.total_price_amount")]
    [InlineData("Billing.CreateMembershipPlanCommand", "Price", "membership_plans.price_amount")]
    [InlineData("Billing.UpdateMembershipPlanCommand", "Price", "membership_plans.price_amount")]
    [InlineData("Billing.CreatePlanCommand", "MonthlyPrice", "subscription_plans.MonthlyPriceEgp")]
    [InlineData("Billing.CreatePlanCommand", "AnnualPrice", "subscription_plans.AnnualPriceEgp")]
    [InlineData("Billing.UpdatePlanCommand", "MonthlyPrice", "subscription_plans.MonthlyPriceEgp")]
    [InlineData("Billing.UpdatePlanCommand", "AnnualPrice", "subscription_plans.AnnualPriceEgp")]
    [InlineData("Scheduling.LogSessionExercisesCommand", "Items.0.Weight", "session_exercise_logs.Weight")]
    [InlineData("Scheduling.UpdateSessionExerciseLogCommand", "Weight", "session_exercise_logs.Weight")]
    [InlineData("Progress.LogInBodyScanCommand", "Values.SkeletalMuscleMassKg", "body_metric_entries.composition_skeletal_muscle_kg")]
    [InlineData("Progress.LogInBodyScanCommand", "Values.BodyWaterKg", "body_metric_entries.composition_body_water_kg")]
    public void A_number_that_is_taken_fits(string command, string answer, string column) =>
        ((double)Probe(command).LargestTaken(answer)).Should().BeLessThan(RoomFor(Column(column)));

    // Without a price for the whole package it is sessions times price, and that has to fit too.
    [Theory]
    [InlineData("Billing.CreatePackageTemplateCommand")]
    [InlineData("Billing.UpdatePackageTemplateCommand")]
    public void The_dearest_package_that_can_be_made_can_be_saved(string command) =>
        ((double)Probe(command).LargestTaken("SessionCount") * Probe(command).LargestTaken("PricePerSession"))
            .Should().BeLessThan(RoomFor(Column("session_package_templates.total_price_amount")));

    // "decimal(10,2)" has room for eight figures before the point.
    private static double RoomFor(IReadOnlyProperty column)
    {
        var figures = column.GetColumnType().Split('(', ',', ')');
        return Math.Pow(10, int.Parse(figures[1]) - int.Parse(figures[2]));
    }

    private static FormProbe Probe(string command) => FormLimitsTests.ProbeOf(LinkedAnswersTests.CommandNamed(command));

    private static IReadOnlyProperty Column(string column)
    {
        var (table, name) = (column.Split('.')[0], column.Split('.')[1]);
        return DbContexts.All.Select(type => DbContexts.Create(type).Model)
            .SelectMany(model => model.GetEntityTypes()).Where(entity => entity.GetTableName() == table)
            .SelectMany(entity => entity.GetProperties()).First(property => property.GetColumnName() == name);
    }
}
