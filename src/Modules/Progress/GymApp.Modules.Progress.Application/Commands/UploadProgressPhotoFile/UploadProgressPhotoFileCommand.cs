using GymApp.Common.Application.Messaging;
using GymApp.Modules.Progress.Application.DTOs;

namespace GymApp.Modules.Progress.Application.Commands.UploadProgressPhotoFile;

/// <summary>The member uploads the image itself (multipart); it is stored and served only to them (and their coach when shared).</summary>
public sealed record UploadProgressPhotoFileCommand(
    Guid UserId,
    Guid GymId,
    Stream Content,
    string? Angle,
    DateOnly Date,
    string? Notes) : ICommand<ProgressPhotoDto>;
