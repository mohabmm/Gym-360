using GymApp.Common.Application.Tenancy;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Commands.ClearKioskPin;
using GymApp.Modules.Gyms.Application.Commands.CreateAnnouncement;
using GymApp.Modules.Gyms.Application.Commands.SetKioskPin;
using GymApp.Modules.Gyms.Application.Commands.UpdateAnnouncement;
using GymApp.Modules.Gyms.Application.Commands.UpdateGym;
using GymApp.Modules.Gyms.Application.Commands.UpdateOperatingHours;
using GymApp.Modules.Gyms.Application.Commands.UpdateSeasonalHours;
using GymApp.Modules.Gyms.Application.Commands.UpdateSections;
using GymApp.Modules.Gyms.Application.Commands.UpdateSessionPolicy;
using GymApp.Modules.Gyms.Application.DTOs;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Tests.Application.Gyms;

/// <summary>The gym's own settings: cancellation rule, opening hours, Ramadan hours, kiosk PIN, announcements.</summary>
public class GymSettingsCommandTests
{
    private readonly IGymRepository _gyms = Substitute.For<IGymRepository>();
    private readonly IGymSessionPolicyRepository _policies = Substitute.For<IGymSessionPolicyRepository>();
    private readonly IGymSeasonalHoursRepository _seasons = Substitute.For<IGymSeasonalHoursRepository>();
    private readonly IAnnouncementRepository _announcements = Substitute.For<IAnnouncementRepository>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly Gym _gym;

    public GymSettingsCommandTests()
    {
        _gym = _gyms.HasOpenGym();
        _seasons.GetByGymIdAsync(_gym.Id, Arg.Any<CancellationToken>()).Returns(new List<GymSeasonalHours>());
    }

    private Task ShouldBeSavedAsync(int times = 1) =>
        _unitOfWork.Received(times).SaveChangesAsync(Arg.Any<CancellationToken>());

    private UpdateSessionPolicyCommand SixHours => new(_gym.Id, CancellationWindowHours: 6, 3, 30, "FlagOnly");

    private Task<Result> SetPolicyAsync(UpdateSessionPolicyCommand policy) =>
        new UpdateSessionPolicyCommandHandler(_gyms, _policies, _unitOfWork).Handle(policy, CancellationToken.None);

    // Q5: the gym sets how late a member may cancel. The value here decides who loses a session.
    [Fact]
    public async Task The_cancellation_window_is_saved_and_then_replaced()
    {
        GymSessionPolicy? policy = null;
        await _policies.AddAsync(Arg.Do<GymSessionPolicy>(p => policy = p), Arg.Any<CancellationToken>());

        await SetPolicyAsync(SixHours);
        policy!.CancellationWindowHours.Should().Be(6);

        _policies.GetByGymIdAsync(_gym.Id, Arg.Any<CancellationToken>()).Returns(policy);
        await SetPolicyAsync(SixHours with { CancellationWindowHours = 12, NoshowAction = "suspendbooking" });

        (policy.CancellationWindowHours, policy.NoshowThreshold, policy.NoshowWindowDays, policy.NoshowAction)
            .Should().Be((12, 3, 30, NoshowAction.SuspendBooking));
        await _policies.ReceivedWithAnyArgs(1).AddAsync(default!, default);
        await ShouldBeSavedAsync(times: 2);
    }

    [Theory]
    [InlineData("Shout")]
    [InlineData("99")]
    public async Task An_unknown_no_show_action_is_refused(string action)
    {
        (await SetPolicyAsync(SixHours with { NoshowAction = action })).Outcome().Should().Be("Gyms.InvalidNoshowAction");
        await ShouldBeSavedAsync(times: 0);
    }

    private static DayScheduleDto Day(string day) => new(day, OpenTime: "06:00", CloseTime: "23:30", IsClosed: false);

    private Task<Result> SetHoursAsync(params DayScheduleDto[] days) =>
        new UpdateOperatingHoursCommandHandler(_gyms, _unitOfWork)
            .Handle(new UpdateOperatingHoursCommand(_gym.Id, days.ToList()), CancellationToken.None);

    [Fact]
    public async Task Opening_hours_are_saved_as_typed()
    {
        await SetHoursAsync(Day("friday") with { OpenTime = "14:00" }, Day("Saturday") with { IsClosed = true });

        _gym.OperatingHours.Should().Equal(
            new DaySchedule(DayOfWeek.Friday, new TimeOnly(14, 0), new TimeOnly(23, 30), false),
            new DaySchedule(DayOfWeek.Saturday, new TimeOnly(6, 0), new TimeOnly(23, 30), true));
        await ShouldBeSavedAsync();
    }

    [Fact]
    public async Task Hours_that_make_no_sense_are_refused()
    {
        (await SetHoursAsync(Day("Someday"))).Outcome().Should().Be("Gyms.InvalidDayOfWeek");
        (await SetHoursAsync(Day("9"))).Outcome().Should().Be("Gyms.InvalidDayOfWeek");
        (await SetHoursAsync(Day("Friday") with { OpenTime = "26:00" })).Outcome().Should().Be("Gyms.InvalidTime");
        (await SetHoursAsync(Day("Friday") with { CloseTime = "late" })).Outcome().Should().Be("Gyms.InvalidTime");
        await ShouldBeSavedAsync(times: 0);
    }

    private static SeasonalOverrideInput Ramadan(params DayScheduleDto[] days) =>
        new("Ramadan", StartDate: "2027-02-08", EndDate: "2027-03-09", IsActive: true, days.ToList());

    private Task<Result> SetSeasonAsync(SeasonalOverrideInput season) =>
        new UpdateSeasonalHoursCommandHandler(_gyms, _seasons, _unitOfWork)
            .Handle(new UpdateSeasonalHoursCommand(_gym.Id, new List<SeasonalOverrideInput> { season }), CancellationToken.None);

    // Q32: Ramadan hours replace last year's, with the dates and times the owner typed.
    [Fact]
    public async Task Ramadan_hours_replace_the_ones_saved_before()
    {
        var lastYear = GymSeasonalHours.Create(_gym.Id, new SeasonalHoursDetails
        {
            Name = "Ramadan 2026", StartDate = new(2026, 2, 18), EndDate = new(2026, 3, 19), DaySchedules = new List<DaySchedule>(),
        });
        _seasons.GetByGymIdAsync(_gym.Id, Arg.Any<CancellationToken>()).Returns(new List<GymSeasonalHours> { lastYear });
        GymSeasonalHours? saved = null;
        await _seasons.AddAsync(Arg.Do<GymSeasonalHours>(s => saved = s), Arg.Any<CancellationToken>());

        await SetSeasonAsync(Ramadan(Day("Sunday") with { OpenTime = "20:00", CloseTime = "02:00" }));

        _seasons.Received(1).Remove(lastYear);
        (saved!.StartDate, saved.EndDate, saved.IsActive).Should().Be((new DateOnly(2027, 2, 8), new DateOnly(2027, 3, 9), true));
        saved.DaySchedules.Should().Equal(new DaySchedule(DayOfWeek.Sunday, new TimeOnly(20, 0), new TimeOnly(2, 0), false));
        await ShouldBeSavedAsync();
    }

    [Fact]
    public async Task A_season_that_ends_before_it_starts_or_has_no_real_dates_or_days_is_refused()
    {
        SeasonalOverrideParser.Parse(Ramadan() with { StartDate = "2027-03-20", EndDate = "2027-03-20" }).IsSuccess.Should().BeTrue("Eid: one day is a season");
        (await SetSeasonAsync(Ramadan() with { StartDate = "2027-03-09", EndDate = "2027-02-08" })).Outcome().Should().Be("Gyms.InvalidDateRange");
        (await SetSeasonAsync(Ramadan() with { StartDate = "soon" })).Outcome().Should().Be("Gyms.InvalidDate");
        (await SetSeasonAsync(Ramadan() with { EndDate = "later" })).Outcome().Should().Be("Gyms.InvalidDate");
        (await SetSeasonAsync(Ramadan(Day("9")))).Outcome().Should().Be("Gyms.InvalidDayOfWeek");
        (await SetSeasonAsync(Ramadan(Day("Friday") with { CloseTime = "x" }))).Outcome().Should().Be("Gyms.InvalidTime");

        await ShouldBeSavedAsync(times: 0);
    }

    // The PIN keeps members out of the reception screen, so changing or removing it needs the old one.
    [Fact]
    public async Task Changing_or_removing_the_kiosk_pin_needs_the_current_one()
    {
        var hasher = Substitute.For<IKioskPinHasher>();
        hasher.Hash(Arg.Any<string>()).Returns(c => "#" + c.Arg<string>());
        hasher.Verify(Arg.Any<string>(), Arg.Any<string>()).Returns(c => "#" + c.ArgAt<string>(0) == c.ArgAt<string>(1));
        async Task<string> SetAsync(SetKioskPinCommand change) =>
            (await new SetKioskPinCommandHandler(_gyms, _unitOfWork, hasher).Handle(change, default)).Outcome();
        async Task<string> ClearAsync(ClearKioskPinCommand removal) =>
            (await new ClearKioskPinCommandHandler(_gyms, _unitOfWork, hasher).Handle(removal, default)).Outcome();

        (await SetAsync(new(_gym.Id, "1111", null))).Should().Be("ok", "there was no PIN yet");
        (await SetAsync(new(_gym.Id, "2222", null))).Should().Be("Gyms.KioskPinCurrentRequired");
        (await SetAsync(new(_gym.Id, "2222", "9999"))).Should().Be("Gyms.KioskPinCurrentIncorrect");
        (await ClearAsync(new(_gym.Id, "9999"))).Should().Be("Gyms.KioskPinCurrentIncorrect");
        _gym.KioskPinHash.Should().Be("#1111");

        (await SetAsync(new(_gym.Id, "2222", "1111"))).Should().Be("ok");
        (await ClearAsync(new(_gym.Id, "2222"))).Should().Be("ok");
        _gym.KioskPinHash.Should().BeNull();
        await ShouldBeSavedAsync(times: 3);
    }

    private Announcement Posted(bool published)
    {
        var post = Announcement.Create(_gym.Id, new AnnouncementDetails
        {
            Title = "Pool closed", Content = "Friday only", Category = AnnouncementCategory.General, TargetAudience = TargetAudience.Members,
        }, scheduledAt: null, createdBy: Guid.NewGuid());
        if (published) post.Publish();
        _announcements.GetByIdAsync(post.Id, Arg.Any<CancellationToken>()).Returns(post);
        return post;
    }

    private Task<Result> EditAsync(Announcement post, UpdateAnnouncementCommand edit) =>
        new UpdateAnnouncementCommandHandler(_announcements, _unitOfWork, _events)
            .Handle(edit with { AnnouncementId = post.Id }, CancellationToken.None);

    private UpdateAnnouncementCommand NoChange => new(_gym.Id, Guid.Empty, null, null, null, null, null);

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task The_show_hide_switch_changes_nothing_in_the_text(bool show)
    {
        var post = Posted(published: !show);

        await EditAsync(post, NoChange with { IsActive = show });

        (post.PublishedAt is not null).Should().Be(show);
        (post.Title, post.Content, post.TargetAudience).Should().Be(("Pool closed", "Friday only", TargetAudience.Members));
        await ShouldBeSavedAsync();
    }

    private async Task<(AnnouncementCategory, TargetAudience, bool IsPublished)> PostAsync(CreateAnnouncementCommand post)
    {
        Announcement? saved = null;
        await _announcements.AddAsync(Arg.Do<Announcement>(a => saved = a), Arg.Any<CancellationToken>());
        await new CreateAnnouncementCommandHandler(_gyms, _announcements, _unitOfWork, _events).Handle(post, CancellationToken.None);
        return (saved!.Category, saved.TargetAudience, saved.PublishedAt.HasValue);
    }

    [Fact]
    public async Task A_new_announcement_goes_out_at_once_in_its_category_or_as_general_news_for_all()
    {
        var offer = new CreateAnnouncementCommand(_gym.Id, "Open day", "Friday", null, "offer", "members", null, Guid.NewGuid());

        (await PostAsync(offer)).Should().Be((AnnouncementCategory.Offer, TargetAudience.Members, true));
        (await PostAsync(offer with { Category = "99", TargetAudience = "99" }))
            .Should().Be((AnnouncementCategory.General, TargetAudience.All, true));
        await ShouldBeSavedAsync(times: 2);
    }

    [Fact]
    public async Task An_edit_with_a_category_we_do_not_know_keeps_the_old_one()
    {
        var post = Posted(published: true);

        await EditAsync(post, NoChange with { Title = "Pool open", Category = "99", TargetAudience = "Trainers" });

        (post.Title, post.Content, post.Category, post.TargetAudience).Should().Be(
            ("Pool open", "Friday only", AnnouncementCategory.General, TargetAudience.Trainers));
    }

    // Q31: the gym ticks the sections it has; an unticked one is switched off, not forgotten.
    [Fact]
    public async Task Ticking_the_gyms_sections_adds_the_new_and_switches_off_the_rest()
    {
        var sections = Substitute.For<IGymSectionRepository>();
        var (men, mixed) = (GymSection.Create(_gym.Id, SectionType.Mens, null), GymSection.Create(_gym.Id, SectionType.Mixed, null));
        men.Deactivate();
        sections.GetByGymIdAsync(_gym.Id, Arg.Any<CancellationToken>()).Returns(new List<GymSection> { men, mixed });
        async Task<string> TickAsync(params string[] ticked) =>
            (await new UpdateSectionsCommandHandler(_gyms, sections, _unitOfWork).Handle(new(_gym.Id, ticked.ToList()), default)).Outcome();

        (await TickAsync("Mens", "womens")).Should().Be("ok");
        (await TickAsync("99")).Should().Be("Gyms.InvalidSectionType");

        (men.IsActive, mixed.IsActive).Should().Be((true, false));
        await sections.Received(1).AddAsync(Arg.Is<GymSection>(s => s.SectionType == SectionType.Womens && s.IsActive), Arg.Any<CancellationToken>());
        await ShouldBeSavedAsync();
    }

    [Fact]
    public async Task Another_gym_cannot_edit_the_announcement()
    {
        var post = Posted(published: true);

        (await EditAsync(post, NoChange with { GymId = Guid.NewGuid(), Title = "Hacked" })).Outcome().Should().Be("Gyms.AnnouncementNotFound");

        post.Title.Should().Be("Pool closed");
    }

    [Fact]
    public async Task Moving_the_gym_changes_its_address_phone_and_facilities_and_keeps_its_name()
    {
        await new UpdateGymCommandHandler(_gyms, _unitOfWork, Substitute.For<IGymProvisioner>()).Handle(
            new UpdateGymCommand(
                _gym.Id, null, "Sheikh Zayed", new AddressDto("Main St", "Giza", "Giza", "Egypt", "12588"),
                new ContactInfoDto("zayed@example.com", "+201000000123"), new List<string> { "Pool" }),
            CancellationToken.None);

        (_gym.Name, _gym.Description, _gym.Address.City, _gym.ContactInfo.Phone).Should().Be(("First Gym", "Sheikh Zayed", "Giza", "+201000000123"));
        _gym.Amenities.Should().Equal("Pool");
    }

    [Fact]
    public async Task Changing_the_gyms_name_keeps_its_address_phone_and_facilities()
    {
        _gym.SetAmenities(new List<string> { "Sauna" });
        var (address, contact) = (_gym.Address, _gym.ContactInfo);

        await new UpdateGymCommandHandler(_gyms, _unitOfWork, Substitute.For<IGymProvisioner>())
            .Handle(new UpdateGymCommand(_gym.Id, "First Gym Zayed", null, null, null, null), CancellationToken.None);

        (_gym.Name, _gym.Description, _gym.Address, _gym.ContactInfo).Should().Be(("First Gym Zayed", "New Cairo", address, contact));
        _gym.Amenities.Should().Equal("Sauna");
        await ShouldBeSavedAsync();
    }
}
