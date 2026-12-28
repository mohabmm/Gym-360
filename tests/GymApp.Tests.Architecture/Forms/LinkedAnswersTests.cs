using FluentAssertions;

namespace GymApp.Tests.Architecture.Forms;

/// <summary>Requests where one answer decides whether another is needed.</summary>
public class LinkedAnswersTests : BaseTest
{
    private const string Nobody = "00000000-0000-0000-0000-000000000000";

    [Theory]
    // A check-in is by the member's card, by their number or by picking them; one of the three is enough.
    [InlineData("Gyms.RecordCheckInCommand", """{"QrToken":null,"MemberNumber":null}""", true)]
    [InlineData("Gyms.RecordCheckInCommand", """{"MemberId":null,"MemberNumber":" "}""", true)]
    [InlineData("Gyms.RecordCheckInCommand", """{"MemberId":null,"QrToken":""}""", true)]
    [InlineData("Gyms.RecordCheckInCommand", """{"MemberId":null,"QrToken":" ","MemberNumber":""}""", false)]
    // Sessions paid for with no package yet: which coach, and how many.
    [InlineData("Billing.RecordPaymentCommand", """{"Purpose":"SessionPackage","ReferenceId":null}""", true)]
    [InlineData("Billing.RecordPaymentCommand", """{"Purpose":"SessionPackage","ReferenceId":null,"TrainerId":null}""", false)]
    [InlineData("Billing.RecordPaymentCommand", """{"Purpose":"SessionPackage","ReferenceId":null,"SessionCount":null}""", false)]
    [InlineData("Billing.RecordPaymentCommand", """{"Purpose":"SessionPackage","TrainerId":null,"SessionCount":null}""", true)]
    [InlineData("Billing.RecordPaymentCommand", """{"Purpose":"Membership","ReferenceId":null,"TrainerId":null,"SessionCount":null}""", true)]
    // Free sessions are free, and at most twenty.
    [InlineData("Billing.QuickAssignSessionPackageCommand", """{"IsTrial":true,"TotalPrice":null,"PaymentMethod":null,"SessionCount":20}""", true)]
    [InlineData("Billing.QuickAssignSessionPackageCommand", """{"IsTrial":true,"TotalPrice":null,"PaymentMethod":null,"SessionCount":21}""", false)]
    [InlineData("Billing.QuickAssignSessionPackageCommand", """{"IsTrial":true,"TotalPrice":100,"PaymentMethod":null}""", false)]
    [InlineData("Billing.QuickAssignSessionPackageCommand", """{"IsTrial":true,"TotalPrice":null,"PaymentMethod":"Cash"}""", false)]
    // A feature switched for one gym is named by its id or by its name.
    [InlineData("Billing.SetGymFeatureOverrideCommand", """{"FeatureCode":null}""", true)]
    [InlineData("Billing.SetGymFeatureOverrideCommand", $$"""{"FeatureId":"{{Nobody}}"}""", true)]
    [InlineData("Billing.SetGymFeatureOverrideCommand", $$"""{"FeatureId":"{{Nobody}}","FeatureCode":" "}""", false)]
    [InlineData("Billing.DeployChangesCommand", """{"Scope":"GYM","TargetId":null}""", false)]
    [InlineData("Billing.DeployChangesCommand", """{"Scope":"All","TargetId":null}""", true)]
    [InlineData("Training.CreateExerciseCommand", """{"Scope":"GymSpecific","GymId":null}""", false)]
    [InlineData("Training.CreateExerciseCommand", """{"Scope":"Global","GymId":null}""", true)]
    [InlineData("Training.AssignWorkoutCommand", """{"StartDate":"2030-01-10","EndDate":"2030-01-09"}""", false)]
    [InlineData("Training.AssignWorkoutCommand", """{"StartDate":"2030-01-10","EndDate":"2030-01-11"}""", true)]
    [InlineData("Scheduling.QuickLogSessionCommand", """{"Date":"2026-12-01","StartTime":null}""", false)]
    [InlineData("Scheduling.QuickLogSessionCommand", """{"Date":null,"StartTime":null}""", true)]
    [InlineData("Scheduling.SetAvailabilityCommand", """{"WeeklySlots":[{"DayOfWeek":1,"StartTime":"11:00:00","EndTime":"10:00:00"}]}""", false)]
    // An exercise is written set by set, or as "3 sets of 10".
    [InlineData("Scheduling.UpdateSessionExerciseLogCommand", """{"SetEntries":null,"Reps":null}""", false)]
    [InlineData("Scheduling.UpdateSessionExerciseLogCommand", """{"SetEntries":null,"Sets":0}""", false)]
    [InlineData("Scheduling.UpdateSessionExerciseLogCommand", """{"SetEntries":[],"Sets":3,"Reps":"10"}""", true)]
    public void One_answer_decides_whether_another_is_needed(string command, string answers, bool taken) =>
        FormLimitsTests.ProbeOf(CommandNamed(command)).TakesWith(answers).Should().Be(taken);

    internal static Type CommandNamed(string command)
    {
        var (module, name) = (command.Split('.')[0], command.Split('.')[1]);
        return GetAssembly(module, "Application").GetTypes().Single(type => type.Name == name);
    }
}
