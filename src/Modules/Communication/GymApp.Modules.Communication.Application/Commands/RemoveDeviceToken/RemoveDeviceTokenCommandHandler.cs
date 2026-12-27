using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Communication.Application.Contracts;

namespace GymApp.Modules.Communication.Application.Commands.RemoveDeviceToken;

internal sealed class RemoveDeviceTokenCommandHandler : ICommandHandler<RemoveDeviceTokenCommand>
{
    private readonly IFcmTokenStore _fcmTokenStore;

    public RemoveDeviceTokenCommandHandler(IFcmTokenStore fcmTokenStore)
    {
        _fcmTokenStore = fcmTokenStore;
    }

    public async Task<Result> Handle(RemoveDeviceTokenCommand command, CancellationToken cancellationToken)
    {
        await _fcmTokenStore.RemoveTokenAsync(command.UserId, command.Token, cancellationToken);
        return Result.Success();
    }
}
