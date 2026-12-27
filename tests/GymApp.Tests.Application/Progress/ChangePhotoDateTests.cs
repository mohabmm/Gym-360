using GymApp.Common.Application.Abstractions;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.Commands.ChangeProgressPhotoDate;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Domain.ValueObjects;

namespace GymApp.Tests.Application.Progress;

/// <summary>The member corrects the day of a photo, e.g. an old one dated the day it was sent.</summary>
public sealed class ChangePhotoDateTests
{
    // 23:30 in Cairo on the 27th.
    private static readonly DateTime Now = new(2026, 12, 27, 21, 30, 0, DateTimeKind.Utc);

    private readonly Guid _member = Guid.NewGuid();
    private readonly IProgressPhotoRepository _photos = Substitute.For<IProgressPhotoRepository>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();
    private readonly ProgressPhoto _photo;

    public ChangePhotoDateTests()
    {
        _clock.UtcNow.Returns(Now);
        _photo = ProgressPhoto.Create(_member, Guid.NewGuid(), new ProgressPhotoDetails
        {
            PhotoUrl = "x", ThumbnailUrl = "x", Angle = PhotoAngle.Front, Date = new DateOnly(2026, 12, 27),
        }).Value;
        _photos.GetByIdAsync(_photo.Id, Arg.Any<CancellationToken>()).Returns(_photo);
    }

    private Task<Result<ProgressPhotoDto>> Change(DateOnly to, Guid? by = null) =>
        new ChangeProgressPhotoDateCommandHandler(_photos, _unitOfWork, _clock)
            .Handle(new ChangeProgressPhotoDateCommand(by ?? _member, _photo.Id, to), default);

    [Fact]
    public async Task The_member_gives_their_photo_the_day_it_was_taken()
    {
        var day = new DateOnly(2026, 9, 3);

        (await Change(day)).Value.Date.Should().Be(day);

        _photo.Date.Should().Be(day);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Nobody_changes_someone_elses_photo()
    {
        (await Change(new DateOnly(2026, 9, 3), by: Guid.NewGuid())).Error.Should().Be(ProgressErrors.PhotoNotFound);

        _photo.Date.Should().Be(new DateOnly(2026, 12, 27));
        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }

    // A phone east of Egypt can already be on the next day; the day after that is nobody's today.
    [Fact]
    public async Task A_day_that_has_not_come_yet_is_refused()
    {
        (await Change(new DateOnly(2026, 12, 28))).IsSuccess.Should().BeTrue();
        (await Change(new DateOnly(2026, 12, 29))).Error.Should().Be(ProgressErrors.PhotoDateInFuture);
    }
}
