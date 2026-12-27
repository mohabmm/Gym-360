using GymApp.Common.Application.Media;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Application.Abstractions;
using GymApp.Modules.Progress.Application.Commands.UploadProgressPhotoFile;
using GymApp.Modules.Progress.Application.DTOs;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Repositories;

namespace GymApp.Tests.Application.Progress;

/// <summary>The member sends a photo from the phone with the side it was taken from.</summary>
public sealed class UploadProgressPhotoFileTests
{
    private readonly IProgressPhotoRepository _photos = Substitute.For<IProgressPhotoRepository>();
    private readonly IProgressUnitOfWork _unitOfWork = Substitute.For<IProgressUnitOfWork>();
    private readonly IGymPlanService _plan = Substitute.For<IGymPlanService>();
    private readonly IMediaStorage _media = Substitute.For<IMediaStorage>();

    public UploadProgressPhotoFileTests()
    {
        _plan.IsFeatureEnabledAsync(Arg.Any<Guid>(), "progress_photos", Arg.Any<CancellationToken>()).Returns(true);
        _media.SaveAsync(Arg.Any<MediaUpload>(), Arg.Any<CancellationToken>()).Returns(Result.Success(new StoredMedia("a.jpg", "image/jpeg", 3)));
    }

    private Task<Result<ProgressPhotoDto>> Upload(string? angle) =>
        new UploadProgressPhotoFileCommandHandler(_photos, _unitOfWork, _plan, _media).Handle(
            new UploadProgressPhotoFileCommand(Guid.NewGuid(), Guid.NewGuid(), new MemoryStream([1, 2, 3]), angle, new DateOnly(2026, 12, 27), null),
            default);

    [Fact]
    public async Task The_side_is_kept_and_front_when_the_phone_names_none()
    {
        (await Upload("back")).Value.Angle.Should().Be("Back");
        (await Upload(null)).Value.Angle.Should().Be("Front");
        await _unitOfWork.Received(2).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Theory]
    [InlineData("99")]
    [InlineData("selfie")]
    public async Task An_unknown_side_is_refused_before_the_picture_is_stored(string angle)
    {
        (await Upload(angle)).Error.Should().Be(ProgressErrors.InvalidPhotoAngle);

        await _media.DidNotReceiveWithAnyArgs().SaveAsync(default!, default);
    }
}
