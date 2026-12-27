using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Commands.CreateAnnouncement;
using GymApp.Modules.Gyms.Application.Commands.UpdateAnnouncement;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.IntegrationEvents;

namespace GymApp.Tests.Application.Gyms;

/// <summary>People are told about an announcement once: when it first goes out, never while it is a draft.</summary>
public sealed class AnnouncementNoticeTests
{
    private readonly IGymRepository _gyms = Substitute.For<IGymRepository>();
    private readonly IAnnouncementRepository _announcements = Substitute.For<IAnnouncementRepository>();
    private readonly IIntegrationEventPublisher _events = Substitute.For<IIntegrationEventPublisher>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly CreateAnnouncementCommand _news;
    private Announcement? _saved;

    public AnnouncementNoticeTests()
    {
        var gym = _gyms.HasOpenGym();
        _news = new(gym.Id, "Pool closed", "Friday only", null, "General", "Members", ScheduledAt: null, CreatedBy: Guid.NewGuid());
        _announcements.AddAsync(Arg.Do<Announcement>(a => _saved = a), Arg.Any<CancellationToken>());
        _announcements.GetByIdAsync(Arg.Any<Guid>(), Arg.Any<CancellationToken>()).Returns(_ => _saved);
    }

    private Task PostAsync(CreateAnnouncementCommand post) =>
        new CreateAnnouncementCommandHandler(_gyms, _announcements, _unitOfWork, _events).Handle(post, CancellationToken.None);

    private Task ShowAsync(bool isActive) =>
        new UpdateAnnouncementCommandHandler(_announcements, _unitOfWork, _events)
            .Handle(new(_news.GymId, _saved!.Id, null, null, null, null, isActive), CancellationToken.None);

    private void PeopleShouldBeTold(int times) =>
        _events.ReceivedWithAnyArgs(times).Enqueue(default!);

    [Fact]
    public async Task Publishing_tells_the_people_it_is_for()
    {
        await PostAsync(_news);

        PeopleShouldBeTold(times: 1);
        _events.Received(1).Enqueue(new AnnouncementPublishedIntegrationEvent(
            _news.GymId, _saved!.Id, "Pool closed", AnnouncementAudiences.Members));
    }

    [Fact]
    public async Task A_draft_is_not_published_and_tells_nobody_until_it_is()
    {
        await PostAsync(_news with { IsDraft = true });

        _saved!.PublishedAt.Should().BeNull();
        PeopleShouldBeTold(times: 0);

        await ShowAsync(true);

        PeopleShouldBeTold(times: 1);
    }

    [Fact]
    public async Task A_scheduled_one_tells_nobody_yet()
    {
        await PostAsync(_news with { ScheduledAt = DateTime.UtcNow.AddDays(1) });

        PeopleShouldBeTold(times: 0);
    }

    [Fact]
    public async Task Hiding_it_and_showing_it_again_does_not_tell_them_twice()
    {
        await PostAsync(_news);

        await ShowAsync(false);
        await ShowAsync(true);

        _saved!.PublishedAt.Should().NotBeNull();
        PeopleShouldBeTold(times: 1);
    }
}
