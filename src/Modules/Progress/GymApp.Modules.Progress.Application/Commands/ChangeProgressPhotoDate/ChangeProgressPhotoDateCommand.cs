using GymApp.Common.Application.Messaging;
using GymApp.Modules.Progress.Application.DTOs;

namespace GymApp.Modules.Progress.Application.Commands.ChangeProgressPhotoDate;

/// <summary>The member says which day their own photo was taken.</summary>
public sealed record ChangeProgressPhotoDateCommand(Guid UserId, Guid PhotoId, DateOnly Date) : ICommand<ProgressPhotoDto>;
