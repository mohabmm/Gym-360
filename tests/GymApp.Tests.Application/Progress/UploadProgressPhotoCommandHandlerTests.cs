using GymApp.Modules.Billing.Shared;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Commands.UploadProgressPhoto;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Entities;
using GymApp.Modules.Progress.Domain.Enums;
using GymApp.Modules.Progress.Domain.Repositories;
using GymApp.Modules.Progress.Application.Abstractions;

namespace GymApp.Tests.Application.Progress;

/// <summary>A gym with photos on, 50 a member; this member has 5.</summary>
public class UploadProgressPhotoCommandHandlerTests
{
    private static readonly UploadProgressPhotoCommand Photo = new(
        UserId: Guid.NewGuid(),
        GymId: Guid.NewGuid(),
        PhotoUrl: "https://storage.example.com/photo.jpg",
        ThumbnailUrl: "https://storage.example.com/thumb.jpg",
        Angle: "Front",
        Date: DateOnly.FromDateTime(DateTime.UtcNow),
        Notes: "Week 4 progress");

    private readonly IProgressPhotoRepository _repository = Substitute.For<IProgressPhotoRepository>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();
    private readonly IGymPlanService _planService = Substitute.For<IGymPlanService>();
    private readonly List<ProgressPhoto> _saved = [];

    public UploadProgressPhotoCommandHandlerTests()
    {
        TheGymHasPhotos(on: true);
        TheMemberHas(photos: 5, limit: 50);
        _repository.AddAsync(Arg.Do<ProgressPhoto>(_saved.Add), Arg.Any<CancellationToken>());
    }

    private void TheGymHasPhotos(bool on) =>
        _planService.IsFeatureEnabledAsync(Photo.GymId, "progress_photos", Arg.Any<CancellationToken>()).Returns(on);

    private void TheMemberHas(int photos, int limit)
    {
        _planService.GetPhotoLimitPerMemberAsync(Photo.GymId, Arg.Any<CancellationToken>()).Returns(limit);
        _repository.GetCountAsync(Photo.UserId, Photo.GymId, Arg.Any<CancellationToken>()).Returns(photos);
    }

    private Task<Result<Guid>> Upload(UploadProgressPhotoCommand photo) =>
        new UploadProgressPhotoCommandHandler(_repository, _unitOfWork, _planService).Handle(photo, CancellationToken.None);

    [Fact]
    public async Task Handle_FeatureEnabled_UploadsPhoto()
    {
        var result = await Upload(Photo);

        result.Value.Should().NotBeEmpty();
        _saved.Should().ContainSingle(p => p.UserId == Photo.UserId && p.GymId == Photo.GymId && p.Date == Photo.Date);
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // The before/after compares a side photo with a side photo, so the angle must survive the upload.
    [Theory]
    [InlineData("side", PhotoAngle.Side)]
    [InlineData("Back", PhotoAngle.Back)]
    public async Task Handle_KeepsTheAngle(string sent, PhotoAngle kept)
    {
        await Upload(Photo with { Angle = sent });

        _saved.Single().Angle.Should().Be(kept);
    }

    [Theory]
    [InlineData("99")]
    [InlineData("selfie")]
    public async Task Handle_UnknownAngle_IsRefused(string angle)
    {
        (await Upload(Photo with { Angle = angle })).Error.Should().Be(ProgressErrors.InvalidPhotoAngle);

        _saved.Should().BeEmpty();
    }

    [Fact]
    public async Task Handle_NoLimit_MeansUnlimited()
    {
        TheMemberHas(photos: 500, limit: 0);

        (await Upload(Photo)).IsSuccess.Should().BeTrue();
    }

    [Fact]
    public async Task Handle_FeatureDisabled_ReturnsFeatureNotAvailable()
    {
        TheGymHasPhotos(on: false);

        (await Upload(Photo)).Error.Code.Should().Be("PLAN.FEATURE_NOT_AVAILABLE");

        _saved.Should().BeEmpty();
    }

    [Fact]
    public async Task Handle_PhotoLimitReached_ReturnsFailure()
    {
        TheMemberHas(photos: 10, limit: 10);

        (await Upload(Photo)).Error.Code.Should().Be(ProgressErrors.PhotoLimitReached.Code);
    }

    [Fact]
    public async Task Handle_UnderPhotoLimit_UploadsSuccessfully()
    {
        TheMemberHas(photos: 9, limit: 10);

        (await Upload(Photo)).IsSuccess.Should().BeTrue();
    }
}
