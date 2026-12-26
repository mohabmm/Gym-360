using GymApp.Modules.Identity.Shared;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Domain.Errors;

namespace GymApp.Modules.Identity.Application.Commands.AdminUsers;

internal sealed class UpdateAdminUserCommandHandler : ICommandHandler<UpdateAdminUserCommand>
{
    private readonly IUserProfileUpdater _profileUpdater;

    public UpdateAdminUserCommandHandler(IUserProfileUpdater profileUpdater)
    {
        _profileUpdater = profileUpdater;
    }

    public async Task<Result> Handle(UpdateAdminUserCommand request, CancellationToken cancellationToken)
    {
        var outcome = await _profileUpdater.UpdateAsync(
            request.UserId, new UserProfileChanges(request.FirstName, request.LastName, request.Phone), cancellationToken);

        return outcome switch
        {
            UserProfileUpdateOutcome.Updated => Result.Success(),
            UserProfileUpdateOutcome.InvalidPhone => Result.Failure(UserErrors.InvalidPhoneNumber),
            UserProfileUpdateOutcome.PhoneTaken => Result.Failure(UserErrors.PhoneUsedByAnotherAccount),
            _ => Result.Failure(UserErrors.NotFound(request.UserId))
        };
    }
}
