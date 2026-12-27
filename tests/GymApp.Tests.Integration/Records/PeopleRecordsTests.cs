using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.Infrastructure.Data;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;
using GymApp.Modules.Progress.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Records;

/// <summary>What a gym keeps about its people, and what a member keeps about their body.</summary>
public sealed class PeopleRecordsTests : RecordsTest
{
    private readonly RecordShelf _gyms;
    private readonly RecordShelf _progress;

    public PeopleRecordsTests(IntegrationTestWebAppFactory factory) : base(factory) =>
        (_gyms, _progress) = (RecordShelf.Of<GymsDbContext>(factory), RecordShelf.Of<ProgressDbContext>(factory));

    [Fact]
    public async Task The_last_visit_is_this_members_at_this_gym()
    {
        CheckIn Visit() => CheckIn.Create(Gym, Member, CheckInMethod.Manual);
        (string, object?) At(DateTime moment) => (nameof(CheckIn.CheckedInAt), moment);
        var last = await _gyms.PutAsync(Visit, At(Noon.AddDays(1)));
        var first = await _gyms.PutAsync(Visit, At(Noon));
        var elsewhere = await _gyms.PutAsync(Visit, At(Noon.AddDays(2)), (nameof(CheckIn.GymId), Another));
        await _gyms.PutAsync(Visit, At(Noon.AddDays(2)), (nameof(CheckIn.MemberId), Another));
        var visits = GetService<ICheckInRepository>();

        (await visits.GetLatestForMemberAsync(Gym, Member))!.Id.Should().Be(last.Id);
        (await visits.ListForMemberAsync(Member)).Select(visit => visit.Id).Should().Equal([elsewhere.Id, last.Id, first.Id], "their own data goes with them");
    }

    [Fact]
    public async Task Notes_about_a_member_stay_with_that_member_and_gym_newest_first()
    {
        MemberNote Note() => MemberNote.Create(Gym, Member, Coach, "Sore knee");
        var old = await _gyms.PutAsync(Note, (nameof(MemberNote.CreatedAt), Noon));
        var recent = await _gyms.PutAsync(Note, (nameof(MemberNote.CreatedAt), Noon.AddDays(1)));
        await _gyms.PutNeighboursAsync(Note, (nameof(MemberNote.GymId), Another), (nameof(MemberNote.MemberId), Another));

        (await GetService<IMemberNoteRepository>().GetByMemberAsync(Gym, Member)).Select(note => note.Id).Should().Equal(recent.Id, old.Id);
    }

    [Fact]
    public async Task A_members_card_intake_form_and_a_coachs_rate_and_request_are_per_gym()
    {
        GymMember Card() => GymMember.Create(Gym, Member, $"{Random.Shared.Next(1, 99999)}", null);
        MemberOnboarding Form() => MemberOnboarding.Create(Gym, Member, new OnboardingDetails { Injuries = "Knee" });
        TrainerRate Rate() => TrainerRate.Create(Gym, Coach, 150m, Another);
        GymTrainerRequest Request() => GymTrainerRequest.CreatePending(Gym, Coach);
        await _gyms.PutNeighboursAsync(Card, (nameof(GymMember.GymId), Another), (nameof(GymMember.MemberId), Another));
        await _gyms.PutNeighboursAsync(Form, (nameof(MemberOnboarding.GymId), Another), (nameof(MemberOnboarding.MemberId), Another));
        await _gyms.PutNeighboursAsync(Rate, (nameof(TrainerRate.GymId), Another), (nameof(TrainerRate.TrainerId), Another));
        await _gyms.PutNeighboursAsync(Request, (nameof(GymTrainerRequest.GymId), Another), (nameof(GymTrainerRequest.TrainerId), Another));
        async Task<Guid?[]> FoundAsync() =>
        [
            (await GetService<IGymMemberRepository>().GetAsync(Gym, Member))?.Id, (await GetService<IMemberOnboardingRepository>().GetByMemberAsync(Gym, Member))?.Id,
            (await GetService<ITrainerRateRepository>().GetByTrainerAsync(Gym, Coach))?.Id, (await GetService<IGymTrainerRequestRepository>().GetAsync(Gym, Coach))?.Id,
        ];
        (await FoundAsync()).Should().Equal(null, null, null, null);

        var (card, form, rate, request) = (await _gyms.PutAsync(Card), await _gyms.PutAsync(Form), await _gyms.PutAsync(Rate), await _gyms.PutAsync(Request));

        (await FoundAsync()).Should().Equal(card.Id, form.Id, rate.Id, request.Id);
    }

    [Fact]
    public async Task Staff_are_the_gyms_own()
    {
        StaffRole Job() => StaffRole.Create(Gym, Member, StaffRoleType.Manager);
        await _gyms.PutNeighboursAsync(Job, (nameof(StaffRole.GymId), Another));
        var colleague = await _gyms.PutAsync(Job, (nameof(StaffRole.UserId), Another));
        var staff = GetService<IStaffRoleRepository>();
        (await staff.GetByUserAndGymAsync(Member, Gym)).Should().BeNull();

        var job = await _gyms.PutAsync(Job);

        (await staff.GetByUserAndGymAsync(Member, Gym))!.Id.Should().Be(job.Id);
        (await staff.GetByGymIdAsync(Gym)).Select(row => row.Id).Should().BeEquivalentTo([job.Id, colleague.Id]);
    }

    [Fact]
    public async Task Uploaded_member_sheets_are_listed_for_their_gym_newest_first_page_by_page()
    {
        DataImportJob Sheet() => DataImportJob.Create(Gym, Another, new DataImportFile
        {
            Source = DataImportSource.Excel, OriginalFileName = "members.xlsx", StoragePath = "x", FileSizeBytes = 10,
        });
        var sheets = new List<Guid>();
        foreach (var day in new[] { 0, 1, 2 })
            sheets.Insert(0, (await _gyms.PutAsync(Sheet, (nameof(DataImportJob.CreatedAt), Noon.AddDays(day)))).Id);
        await _gyms.PutNeighboursAsync(Sheet, (nameof(DataImportJob.GymId), Another));
        var jobs = GetService<IDataImportJobRepository>();

        (await jobs.ListByGymAsync(Gym, 0, 2)).Select(job => job.Id).Should().Equal(sheets.Take(2));
        (await jobs.ListByGymAsync(Gym, 2, 2)).Select(job => job.Id).Should().Equal(sheets.Skip(2));
    }

    private BodyMetricEntry Weighed(DateOnly on) => BodyMetricEntry.Create(new BodyMetricEntryDetails
    {
        UserId = Member, GymId = Gym, Date = on, Source = MetricSource.SelfReported, LoggedBy = Member, Reading = new BodyMetricReading { Weight = 80m, WeightUnit = WeightUnit.Kg },
    }).Value;

    [Fact]
    public async Task A_members_weights_are_theirs_on_the_days_asked_for()
    {
        var first = await _progress.PutAsync(() => Weighed(Day));
        var last = await _progress.PutAsync(() => Weighed(Day.AddDays(4)));
        var later = await _progress.PutAsync(() => Weighed(Day.AddDays(5)));
        await _progress.PutAsync(() => Weighed(Day.AddDays(-1)));
        foreach (var other in new[] { nameof(BodyMetricEntry.UserId), nameof(BodyMetricEntry.GymId) })
            await _progress.PutAsync(() => Weighed(Day.AddDays(3)), (other, Another));
        await _progress.PutAsync(() => Weighed(Day.AddDays(9)), (nameof(BodyMetricEntry.UserId), Another));
        var weights = GetService<IBodyMetricEntryRepository>();

        (await weights.GetByUserAsync(Member, Gym, new DateRange(Day, Day.AddDays(4)))).Select(entry => entry.Id).Should().Equal(last.Id, first.Id);
        (await weights.GetLatestAsync(Member, Gym))!.Id.Should().Be(later.Id);
        (await weights.GetByUserAndDateAsync(Member, Gym, Day))!.Id.Should().Be(first.Id);
        (await weights.GetByUserAndDateAsync(Member, Gym, Day.AddDays(3))).Should().BeNull();
    }

    [Fact]
    public async Task A_goal_and_a_streak_are_one_persons_in_one_gym()
    {
        ProgressGoal Goal() => ProgressGoal.Create(Member, Gym, new ProgressGoalChoice(ProgressGoalType.LoseFat, 75m, Member)).Value;
        Streak Weeks() => Streak.Create(Member, Gym, StreakType.WeeklyWorkout).Value;
        await _progress.PutNeighboursAsync(Goal, (nameof(ProgressGoal.UserId), Another), (nameof(ProgressGoal.GymId), Another));
        await _progress.PutNeighboursAsync(Weeks, (nameof(Streak.UserId), Another), (nameof(Streak.GymId), Another));
        var (goals, streaks) = (GetService<IProgressGoalRepository>(), GetService<IStreakRepository>());
        (await goals.FindAsync(Member, Gym)).Should().BeNull();
        (await goals.GetAsync(Member, Gym)).Should().BeNull();
        (await streaks.GetByUserAndTypeAsync(Member, Gym, StreakType.WeeklyWorkout)).Should().BeNull();

        var (goal, streak) = (await _progress.PutAsync(Goal), await _progress.PutAsync(Weeks));

        (await goals.FindAsync(Member, Gym))!.Id.Should().Be(goal.Id);
        (await goals.GetAsync(Member, Gym))!.Id.Should().Be(goal.Id);
        (await streaks.GetByUserAndTypeAsync(Member, Gym, StreakType.WeeklyWorkout))!.Id.Should().Be(streak.Id);
    }
}
