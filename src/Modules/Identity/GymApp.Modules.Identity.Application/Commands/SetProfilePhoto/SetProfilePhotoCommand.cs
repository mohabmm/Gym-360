using GymApp.Common.Application.Messaging;

namespace GymApp.Modules.Identity.Application.Commands.SetProfilePhoto;

/// <summary>A picture the person chose for themselves; answers where the apps find it.</summary>
public sealed record SetProfilePhotoCommand(Guid UserId, Guid GymId, Stream Content) : ICommand<string>;
