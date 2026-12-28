using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.Commands.LogBodyMetric;
using GymApp.Modules.Progress.Application.Commands.LogBodyMetricForClient;
using GymApp.Modules.Progress.Application.Commands.Shared;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Tests.Application.Progress;

/// <summary>
/// The coach measures his own client at the first check-in only; after that the member logs from
/// his app. One entry per day: a second save corrects the first.
/// </summary>
public sealed class BodyMetricCommandsTests
{
    private static readonly DateOnly Day = new(2026, 12, 20);

    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _coach = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly IBodyMetricEntryRepository _entries = Substitute.For<IBodyMetricEntryRepository>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();
    private readonly IGymPlanService _plan = Substitute.For<IGymPlanService>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private BodyMetricEntry? _added;

    public BodyMetricCommandsTests()
    {
        _plan.IsFeatureEnabledAsync(_gym, "progress_tracking", Arg.Any<CancellationToken>()).Returns(true);
        _assignments.GetClientsForTrainerAsync(_coach, _gym, Arg.Any<CancellationToken>()).Returns(new List<Guid> { _member });
        EntriesBeforeToday();
        _entries.AddAsync(Arg.Do<BodyMetricEntry>(e => _added = e), Arg.Any<CancellationToken>());
    }

    private void EntriesBeforeToday(params BodyMetricEntry[] entries) =>
        _entries.GetByUserAsync(_member, _gym, new DateRange(DateOnly.MinValue, Day.AddDays(-1)), Arg.Any<CancellationToken>())
            .Returns(entries.ToList());

    private BodyMetricEntry Entry(DateOnly date, MetricSource source = MetricSource.TrainerMeasured) => BodyMetricEntry.Create(new BodyMetricEntryDetails
    {
        UserId = _member, GymId = _gym, Date = date, Source = source, LoggedBy = _member,
        Reading = new BodyMetricReading { Weight = 95m, WeightUnit = WeightUnit.Kg },
    }).Value;

    private Task<Result<Guid>> CoachMeasures(Guid? coach = null) =>
        new LogBodyMetricForClientCommandHandler(new BodyMetricWriter(_entries, _unitOfWork), _plan, _assignments).Handle(
            new LogBodyMetricForClientCommand(coach ?? _coach, _member, _gym, Day, 92m, "kg", 25m, null, "First check-in"), default);

    private Task<Result<Guid>> MemberLogs(string? unit = "kg", string source = "SelfReported") =>
        new LogBodyMetricCommandHandler(new BodyMetricWriter(_entries, _unitOfWork), _plan).Handle(
            new LogBodyMetricCommand(_member, _gym, Day, 92m, unit, null, null, source, _member, null), default);

    private async Task ShouldBeRefused(Task<Result<Guid>> save, string code)
    {
        (await save).Error.Code.Should().Be(code);
        _added.Should().BeNull();
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    [Fact]
    public async Task The_coach_records_the_first_check_in()
    {
        var result = await CoachMeasures();

        result.Value.Should().Be(_added!.Id);
        _added.Should().BeEquivalentTo(new
        {
            UserId = _member, Date = Day, Weight = 92m, BodyFatPercentage = 25m, Source = MetricSource.TrainerMeasured, LoggedBy = _coach,
        });
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task The_coach_corrects_it_the_same_day_without_a_second_entry()
    {
        var today = Entry(Day);
        _entries.GetByUserAndDateAsync(_member, _gym, Day, Arg.Any<CancellationToken>()).Returns(today);

        var result = await CoachMeasures();

        result.Value.Should().Be(today.Id);
        today.Weight.Should().Be(92m);
        _added.Should().BeNull();
        _entries.Received(1).Update(today);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task After_the_first_check_in_the_member_logs_himself()
    {
        EntriesBeforeToday(Entry(Day.AddDays(-30)));

        await ShouldBeRefused(CoachMeasures(), ProgressErrors.CoachFirstMeasurementOnly.Code);
        (await MemberLogs()).IsSuccess.Should().BeTrue();
    }

    // A client who had weighed himself in the app before his first session could never be measured by his coach.
    [Theory]
    [InlineData(MetricSource.SelfReported)]
    [InlineData(MetricSource.InBodyScan)]
    public async Task What_the_member_logged_alone_before_does_not_take_the_first_session_from_the_coach(MetricSource source)
    {
        EntriesBeforeToday(Entry(Day.AddDays(-30), source));

        (await CoachMeasures()).IsSuccess.Should().BeTrue();
    }

    [Fact]
    public async Task A_coach_does_not_measure_another_coachs_client() =>
        await ShouldBeRefused(CoachMeasures(Guid.NewGuid()), ProgressErrors.NotClientOfTrainer.Code);

    [Fact]
    public async Task A_gym_without_progress_tracking_saves_nothing()
    {
        _plan.IsFeatureEnabledAsync(_gym, "progress_tracking", Arg.Any<CancellationToken>()).Returns(false);

        await ShouldBeRefused(CoachMeasures(), "PLAN.FEATURE_NOT_AVAILABLE");
        await ShouldBeRefused(MemberLogs(), "PLAN.FEATURE_NOT_AVAILABLE");
    }

    [Theory]
    [InlineData("lbs", WeightUnit.Lbs)]
    [InlineData("KG", WeightUnit.Kg)]
    [InlineData(null, WeightUnit.Kg)]
    public async Task The_member_logs_in_his_own_unit(string? typed, WeightUnit kept)
    {
        await MemberLogs(typed);

        _added!.WeightUnit.Should().Be(kept);
        _added.Source.Should().Be(MetricSource.SelfReported);
        _added.LoggedBy.Should().Be(_member);
    }
}
