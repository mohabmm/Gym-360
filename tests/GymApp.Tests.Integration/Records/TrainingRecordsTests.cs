using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Enums;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;
using GymApp.Modules.Training.Infrastructure.Data;
using GymApp.Tests.Domain.Training.Plans;
using GymApp.Tests.Integration.Abstractions;
using TrainingProgram = GymApp.Modules.Training.Domain.Entities.Program;

namespace GymApp.Tests.Integration.Records;

/// <summary>Plans, workouts and what a member did of them: always that member's, in that gym.</summary>
public sealed class TrainingRecordsTests : RecordsTest
{
    private readonly RecordShelf _shelf;

    public TrainingRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) => _shelf = RecordShelf.Of<TrainingDbContext>(factory);

    private TrainingPlan Plan() => TrainingPlan.Assign(new PlanAssignment(Gym, Coach, Member, Day, null), PlanSamples.Content());

    private static (string, object?) Is(TrainingPlanStatus status) => (nameof(TrainingPlan.Status), status);

    [Fact]
    public async Task A_member_trains_on_their_one_running_plan_and_keeps_the_old_ones()
    {
        var old = await _shelf.PutAsync(Plan, Is(TrainingPlanStatus.Replaced), (nameof(TrainingPlan.CreatedAt), Noon.AddDays(-30)));
        var running = await _shelf.PutAsync(Plan, (nameof(TrainingPlan.CreatedAt), Noon));
        var otherMember = await _shelf.PutAsync(Plan, (nameof(TrainingPlan.TraineeId), Another));
        var elsewhere = await _shelf.PutAsync(Plan, (nameof(TrainingPlan.GymId), Another));
        var plans = GetService<ITrainingPlanRepository>();

        (await plans.GetActiveForTraineeAsync(Gym, Member))!.Id.Should().Be(running.Id);
        (await plans.ListForTraineeAsync(Gym, Member)).Select(p => p.Id).Should().Equal(running.Id, old.Id);
        (await plans.ListAllForTraineeAsync(Member)).Select(p => p.Id).Should().BeEquivalentTo([running.Id, old.Id, elsewhere.Id], "their own data goes with them");
        (await plans.ListActiveForTraineesAsync(Gym, [Member])).Select(p => p.Id).Should().Equal(running.Id);
        (await plans.CountActiveAsync(Gym)).Should().Be(2, "the running plans of the member and of {0}", otherMember.TraineeId);
        (await plans.GetByIdAsync(Gym, elsewhere.Id)).Should().BeNull();
    }

    private PlanWorkoutCompletion Done()
    {
        var plan = Plan();
        return PlanWorkoutCompletion.Record(plan, PlanCursor.Slots(plan.Document)[0], new PlanWorkoutLog { ClientId = Another, CompletedAt = Noon, CompletedOn = Day, SessionId = Another });
    }

    [Fact]
    public async Task Workouts_done_are_read_by_member_day_plan_and_session()
    {
        var first = await _shelf.PutAsync(Done);
        var last = await _shelf.PutAsync(Done, (nameof(PlanWorkoutCompletion.CompletedOn), Day.AddDays(1)), (nameof(PlanWorkoutCompletion.CompletedAt), Noon.AddDays(1)));
        var early = await _shelf.PutAsync(Done, (nameof(PlanWorkoutCompletion.CompletedOn), Day.AddDays(-1)), (nameof(PlanWorkoutCompletion.CompletedAt), Noon.AddDays(-1)));
        var elsewhere = await _shelf.PutAsync(Done, (nameof(PlanWorkoutCompletion.GymId), Another), (nameof(PlanWorkoutCompletion.CompletedAt), Noon.AddDays(-2)));
        await _shelf.PutNeighboursAsync(Done, (nameof(PlanWorkoutCompletion.TraineeId), Another));
        var done = GetService<IPlanCompletionRepository>();

        (await done.ListForTraineeAsync(Gym, Member, Day)).Select(c => c.Id).Should().Equal(last.Id, first.Id);
        (await done.ListForTraineeAsync(Gym, Member, null)).Select(c => c.Id).Should().Equal(last.Id, first.Id, early.Id);
        (await done.ListForTraineesAsync(Gym, [Member], Day)).Select(c => c.Id).Should().BeEquivalentTo([last.Id, first.Id]);
        (await done.ListAllForTraineeAsync(Member)).Select(c => c.Id).Should().Equal(last.Id, first.Id, early.Id, elsewhere.Id);
        (await done.ListForPlanAsync(Gym, first.PlanId)).Select(c => c.Id).Should().Equal(first.Id);
        (await done.ListForPlanAsync(Gym, elsewhere.PlanId)).Should().BeEmpty();
        (await done.ListForSessionAsync(Gym, first.SessionId!.Value)).Select(c => c.Id).Should().Equal(first.Id);
        (await done.ListForSessionAsync(Gym, elsewhere.SessionId!.Value)).Should().BeEmpty();
        (await done.GetByClientIdAsync(Member, first.ClientId))!.Id.Should().Be(first.Id);
        (await done.GetByClientIdAsync(Another, first.ClientId)).Should().BeNull();
        (await done.GetByClientIdAsync(Member, Another)).Should().BeNull();
    }

    [Fact]
    public async Task The_owners_summary_counts_workouts_that_stand_and_the_members_who_did_them()
    {
        var done = GetService<IPlanCompletionRepository>();
        var period = new PlanWorkoutPeriod { GymId = Gym, Since = Day };
        (await done.CountSinceAsync(period)).Should().Be(new PlanWorkoutTotals(0, 0));
        await _shelf.PutAsync(Done);
        await _shelf.PutAsync(Done);
        await _shelf.PutNeighboursAsync(Done,
            (nameof(PlanWorkoutCompletion.TraineeId), Another), (nameof(PlanWorkoutCompletion.GymId), Another),
            (nameof(PlanWorkoutCompletion.IsVoided), true), (nameof(PlanWorkoutCompletion.CompletedOn), Day.AddDays(-1)));

        (await done.CountSinceAsync(period)).Should().Be(new PlanWorkoutTotals(3, 2));
    }

    [Fact]
    public async Task The_same_workout_sent_twice_by_a_phone_is_kept_once()
    {
        var done = GetService<IPlanCompletionRepository>();
        var workout = Done();
        (await done.TryAddAsync(workout)).Should().BeTrue();
        var again = Done();
        GetService<TrainingDbContext>().Entry(again).Property(c => c.ClientId).CurrentValue = workout.ClientId;

        (await done.TryAddAsync(again)).Should().BeFalse();

        (await done.ListForTraineeAsync(Gym, Member, null)).Should().ContainSingle();
    }

    [Fact]
    public async Task A_ready_program_is_open_for_one_coach_and_one_member()
    {
        var pair = new CoachTrainee(Gym, Coach, Member);
        PlanProgramUnlock Opened() => PlanProgramUnlock.Grant(pair, UnlockLength.ThirtyDays, Another);
        var otherCoachs = await _shelf.PutAsync(Opened, (nameof(PlanProgramUnlock.TrainerId), Another));
        await _shelf.PutNeighboursAsync(Opened, (nameof(PlanProgramUnlock.GymId), Another), (nameof(PlanProgramUnlock.TraineeId), Another));
        var unlocks = GetService<IPlanProgramUnlockRepository>();
        (await unlocks.GetAsync(pair)).Should().BeNull();
        (await unlocks.GetOpenLengthAsync(pair)).Should().BeNull();

        var closed = await _shelf.PutAsync(Opened, (nameof(PlanProgramUnlock.LockedAt), Noon));
        (await unlocks.GetAsync(pair))!.Id.Should().Be(closed.Id);
        (await unlocks.GetOpenLengthAsync(pair)).Should().BeNull("the desk closed it again");

        (await unlocks.GetOpenLengthAsync(pair with { TrainerId = otherCoachs.TrainerId })).Should().Be(UnlockLength.ThirtyDays);
        (await unlocks.ListForTraineeAsync(Gym, Member)).Select(u => u.Id).Should().BeEquivalentTo([closed.Id, otherCoachs.Id]);
    }

    [Fact]
    public async Task A_coach_sees_the_gyms_templates_and_their_own_not_a_colleagues()
    {
        var content = PlanSamples.Content();
        PlanTemplate OfGym() => PlanTemplate.CreateForGym(new TemplateUser(Gym, Another, true), content);
        PlanTemplate OfCoach() => PlanTemplate.CreateForCoach(new TemplateUser(Gym, Coach, false), content);
        var templates = GetService<IPlanTemplateRepository>();
        var mine = await _shelf.PutAsync(OfCoach);
        (await templates.AnyForGymAsync(Gym)).Should().BeFalse("only a coach has one");
        await _shelf.PutNeighboursAsync(OfCoach, (nameof(PlanTemplate.OwnerTrainerId), Another), (nameof(PlanTemplate.GymId), Another));
        await _shelf.PutNeighboursAsync(OfGym, (nameof(PlanTemplate.GymId), Another));
        (await templates.AnyForGymAsync(Gym)).Should().BeFalse();
        var gyms = await _shelf.PutAsync(OfGym, (nameof(PlanTemplate.UpdatedAt), Noon));
        var newer = await _shelf.PutAsync(OfGym, (nameof(PlanTemplate.UpdatedAt), Noon.AddDays(1)));
        await _shelf.PutNeighboursAsync(OfGym, (nameof(PlanTemplate.IsArchived), true));

        (await templates.ListVisibleAsync(Gym, Coach)).Select(t => t.Id).Should().Equal(newer.Id, gyms.Id, mine.Id);
        (await templates.ListVisibleAsync(Gym, null)).Select(t => t.Id).Should().Equal(newer.Id, gyms.Id);
        (await templates.AnyForGymAsync(Gym)).Should().BeTrue();
        (await templates.GetByIdAsync(Another, gyms.Id)).Should().BeNull();
    }

    private WorkoutLog Trained() => WorkoutLog.Create(Member, Gym, new WorkoutLogDetails { Date = Day, StartedAt = Noon });

    [Fact]
    public async Task A_persons_workout_diary_holds_their_days_only()
    {
        var first = await _shelf.PutAsync(Trained);
        var last = await _shelf.PutAsync(Trained, (nameof(WorkoutLog.Date), Day.AddDays(2)));
        await _shelf.PutNeighboursAsync(Trained,
            (nameof(WorkoutLog.UserId), Another), (nameof(WorkoutLog.Date), Day.AddDays(-1)), (nameof(WorkoutLog.Date), Day.AddDays(3)));
        var diary = GetService<IWorkoutLogRepository>();

        (await diary.GetByUserAsync(Member, Day, Day.AddDays(2))).Select(log => log.Id).Should().BeEquivalentTo([first.Id, last.Id]);
    }

    [Fact]
    public async Task Workouts_programs_and_assignments_are_the_coachs_own_in_that_gym()
    {
        Workout Written(bool template) => Workout.Create(Coach, Gym, new WorkoutDetails { Name = "Legs" }, template);
        TrainingProgram Program() => TrainingProgram.Create(Coach, Gym, new ProgramDetails { Name = "Four weeks", DurationWeeks = 4 });
        WorkoutAssignment Given() => WorkoutAssignment.Create(new WorkoutAssignmentDetails
        {
            TrainerId = Coach, ClientId = Member, GymId = Gym, AssignmentType = AssignmentType.Workout, StartDate = Day, WorkoutId = Another,
        });
        var (workout, template, program, given) = (
            await _shelf.PutAsync(() => Written(false)), await _shelf.PutAsync(() => Written(true)), await _shelf.PutAsync(Program), await _shelf.PutAsync(Given));
        var colleagues = await _shelf.PutAsync(() => Written(true), (nameof(Workout.TrainerId), Another));
        await _shelf.PutNeighboursAsync(() => Written(true), (nameof(Workout.GymId), Another));
        await _shelf.PutNeighboursAsync(Program, (nameof(TrainingProgram.GymId), Another), (nameof(TrainingProgram.TrainerId), Another));
        await _shelf.PutNeighboursAsync(Given, (nameof(WorkoutAssignment.GymId), Another), (nameof(WorkoutAssignment.ClientId), Another));
        var workouts = GetService<IWorkoutRepository>();

        (await workouts.GetByTrainerAndGymAsync(Coach, Gym)).Select(w => w.Id).Should().BeEquivalentTo([workout.Id, template.Id]);
        (await workouts.GetTemplatesAsync(Gym)).Select(w => w.Id).Should().BeEquivalentTo([template.Id, colleagues.Id]);
        (await GetService<IProgramRepository>().GetByTrainerAndGymAsync(Coach, Gym)).Select(p => p.Id).Should().Equal(program.Id);
        (await GetService<IWorkoutAssignmentRepository>().GetByClientAsync(Member, Gym)).Select(a => a.Id).Should().Equal(given.Id);
    }

    [Fact]
    public async Task Exercises_are_everybodys_and_the_gyms_own_found_in_either_language()
    {
        var word = $"zz{Guid.NewGuid():N}";
        Exercise Made(ExerciseScope scope) => Exercise.Create(new ExerciseDetails
        {
            Name = $"{word} press", NameAr = $"ضغط {word}ar", Equipment = Equipment.Barbell, Category = ExerciseCategory.Strength, MuscleGroups = [MuscleGroup.Chest],
        }, scope, scope == ExerciseScope.Global ? null : Gym, Another);
        var everybodys = await _shelf.PutAsync(() => Made(ExerciseScope.Global));
        var ours = await _shelf.PutAsync(() => Made(ExerciseScope.GymSpecific));
        await _shelf.PutNeighboursAsync(() => Made(ExerciseScope.GymSpecific), (nameof(Exercise.GymId), Another), (nameof(Exercise.IsActive), false));
        async Task<IEnumerable<Guid>> FindAsync(ExerciseFilter filter) =>
            (await GetService<IExerciseRepository>().GetAllAsync(Gym, filter)).Where(e => e.Name.StartsWith(word)).Select(e => e.Id);
        Guid[] both = [everybodys.Id, ours.Id];

        (await FindAsync(null!)).Should().BeEquivalentTo(both);
        (await FindAsync(new ExerciseFilter { SearchTerm = $"{word} pr" })).Should().BeEquivalentTo(both);
        (await FindAsync(new ExerciseFilter { SearchTerm = $"{word}ar" })).Should().BeEquivalentTo(both);
        (await FindAsync(new ExerciseFilter { SearchTerm = "nothing like it" })).Should().BeEmpty();
        (await FindAsync(new ExerciseFilter { MuscleGroup = MuscleGroup.Chest, Category = ExerciseCategory.Strength, Equipment = Equipment.Barbell })).Should().BeEquivalentTo(both);
        (await FindAsync(new ExerciseFilter { MuscleGroup = MuscleGroup.Back })).Should().BeEmpty();
        (await FindAsync(new ExerciseFilter { Category = ExerciseCategory.Cardio })).Should().BeEmpty();
        (await FindAsync(new ExerciseFilter { Equipment = Equipment.Dumbbell })).Should().BeEmpty();
    }
}
