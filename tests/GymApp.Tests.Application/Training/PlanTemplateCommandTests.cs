using GymApp.Common.Domain;
using GymApp.Modules.Training.Application.TrainingPlans;
using GymApp.Modules.Training.Application.TrainingPlans.Plans;
using GymApp.Modules.Training.Application.TrainingPlans.Templates;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Tests.Application.Training;

/// <summary>Plan templates: a coach owns theirs, the gym's belong to its managers, copies get a name that fits.</summary>
public sealed class PlanTemplateCommandTests : CoachPlanFixture
{
    private static readonly PlanContentInput NewContent = new("Push pull legs", null, "MuscleGain", null, Weeks(1));

    private PlanTemplate GymTemplate(string name = "Full body", string? nameAr = "فول بادي") =>
        Saved(PlanTemplate.CreateForGym(AsManager.AsTemplateUser, Content(name, nameAr)));

    private PlanTemplate CoachTemplate() => Saved(PlanTemplate.CreateForCoach(AsCoach.AsTemplateUser, Content()));

    private PlanTemplate Saved(PlanTemplate template)
    {
        Templates.GetByIdAsync(Gym, template.Id, Arg.Any<CancellationToken>()).Returns(template);
        return template;
    }

    private Task<Result<PlanTemplateDto>> Copy(PlanTemplate source, PlanActor by, string? name = null, string? nameAr = null) =>
        new DuplicatePlanTemplateCommandHandler(Access, Templates, UnitOfWork)
            .Handle(new DuplicatePlanTemplateCommand(by, source.Id, false, name, nameAr), default);

    private Task<Result<PlanTemplateDto>> SaveAsTemplate(TrainingPlan plan, PlanActor by, string? name = null, bool forGym = false) =>
        new SavePlanAsTemplateCommandHandler(Access, Plans, Templates, UnitOfWork)
            .Handle(new SavePlanAsTemplateCommand(by, plan.Id, forGym, name, null), default);

    private UpdatePlanTemplateCommandHandler Editor => new(Access, Templates, UnitOfWork);

    private Task<Result<PlanTemplateDto>> Edit(PlanTemplate template, PlanActor by) =>
        Editor.Handle(new UpdatePlanTemplateCommand(by, template.Id, NewContent), default);

    private Task NothingSaved() => UnitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);

    [Fact]
    public async Task A_coach_makes_a_gym_template_his_own()
    {
        var copy = (await Copy(GymTemplate(), AsCoach)).Value.Summary;

        (copy.Name, copy.NameAr, copy.OwnerTrainerId, copy.CanEdit).Should().Be(("Full body (2)", "فول بادي", Coach, true));
        await Templates.Received(1).AddAsync(Arg.Is<PlanTemplate>(t => t.Id == copy.Id), Arg.Any<CancellationToken>());
        await UnitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // " (2)" used to push a long name past what the database holds, and the coach saw a server error.
    [Fact]
    public async Task The_copy_of_a_template_with_a_long_name_has_a_name_that_fits()
    {
        var copy = await Copy(GymTemplate(name: new string('x', PlanDocumentRules.MaxNameLength)), AsCoach);

        copy.Value.Summary.Name.Should().HaveLength(PlanDocumentRules.MaxNameLength).And.EndWith("x (2)");
    }

    [Theory]
    [InlineData(200, 200, true)]
    [InlineData(201, 1, false)]
    [InlineData(1, 201, false)]
    public async Task A_new_name_is_at_most_200_letters(int name, int nameAr, bool accepted)
    {
        var copy = await Copy(GymTemplate(), AsCoach, new string('x', name), new string('س', nameAr));

        copy.IsSuccess.Should().Be(accepted);
        await UnitOfWork.Received(accepted ? 1 : 0).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_plan_is_not_saved_as_a_template_under_a_name_that_does_not_fit()
    {
        var plan = GivenPlan();

        (await SaveAsTemplate(plan, AsCoach, name: new string('x', 201))).IsFailure.Should().BeTrue();
        await NothingSaved();
        (await SaveAsTemplate(plan, AsCoach, name: " My plan ")).Value.Summary.Name.Should().Be("My plan");
        (await SaveAsTemplate(plan, AsCoach)).Value.Summary.Name.Should().Be("Full body");
        await Templates.Received(2).AddAsync(Arg.Any<PlanTemplate>(), Arg.Any<CancellationToken>());
        await UnitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Only_a_manager_saves_a_template_for_the_whole_gym()
    {
        var plan = GivenPlan();

        (await SaveAsTemplate(plan, AsCoach, forGym: true)).Error.Should().Be(TrainingPlanErrors.TemplateForbidden);
        (await SaveAsTemplate(plan, AsOtherCoach)).Error.Should().Be(TrainingPlanErrors.PlanForbidden);
        await NothingSaved();
    }

    [Fact]
    public async Task A_coach_edits_his_template_and_not_the_gyms()
    {
        var (gyms, his) = (GymTemplate(), CoachTemplate());

        (await Edit(gyms, AsCoach)).Error.Should().Be(TrainingPlanErrors.TemplateForbidden);
        (await Edit(his, AsManager)).Error.Should().Be(TrainingPlanErrors.TemplateForbidden);
        await NothingSaved();
        (await Edit(his, AsCoach)).Value.Summary.Name.Should().Be("Push pull legs");
        (await Edit(gyms, AsManager)).Value.Summary.Name.Should().Be("Push pull legs");
        await UnitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_removed_template_cannot_be_copied_or_edited()
    {
        var template = GymTemplate();
        (await Editor.Handle(new ArchivePlanTemplateCommand(AsManager, template.Id), default)).IsSuccess.Should().BeTrue();
        await UnitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());

        (await Copy(template, AsCoach)).Error.Should().Be(TrainingPlanErrors.TemplateNotFound);
        (await Copy(template, AsManager)).Error.Should().Be(TrainingPlanErrors.TemplateNotFound);
        (await Edit(template, AsManager)).Error.Should().Be(TrainingPlanErrors.TemplateNotFound);
    }

    [Fact]
    public async Task A_template_for_the_whole_gym_is_made_by_a_manager_and_saved()
    {
        Task<Result<PlanTemplateDto>> Create(PlanActor by) =>
            new CreatePlanTemplateCommandHandler(Access, Templates, UnitOfWork).Handle(new CreatePlanTemplateCommand(by, true, NewContent), default);

        (await Create(AsCoach)).Error.Should().Be(TrainingPlanErrors.TemplateForbidden);
        await NothingSaved();

        (await Create(AsManager)).Value.Summary.Scope.Should().Be("Gym");
        await Templates.Received(1).AddAsync(Arg.Any<PlanTemplate>(), Arg.Any<CancellationToken>());
        await UnitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Another_coachs_template_is_not_there_to_copy() =>
        (await Copy(CoachTemplate(), AsOtherCoach)).Error.Should().Be(TrainingPlanErrors.TemplateNotFound);
}
