using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Common.Application.Messaging;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.ValueObjects;
using GymApp.Modules.Identity.IntegrationEvents;

namespace GymApp.Modules.Identity.Application.Services;

/// <summary>Puts a new password on somebody's account, and lets a member or a coach know that it was done.</summary>
internal sealed class FirstPasswordHandOver
{
    private readonly FirstPasswordIssuer _issuer;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IIntegrationEventPublisher _events;
    private readonly ISignInTries _tries;

    public FirstPasswordHandOver(FirstPasswordIssuer issuer, IIdentityUnitOfWork unitOfWork, IIntegrationEventPublisher events, ISignInTries tries)
    {
        _issuer = issuer;
        _unitOfWork = unitOfWork;
        _events = events;
        _tries = tries;
    }

    public async Task<GivenFirstPassword> GiveAsync(User person, PasswordGiver giver, CancellationToken cancellationToken)
    {
        // Always one of their own, whatever the switch says: the account is in use, and everybody knows the shared one.
        var password = _issuer.OneOfTheirOwn();
        person.GiveFirstPassword(new GivenPassword { Hash = password.Hash, GymId = giver.GymId, GivenBy = giver.UserId });

        // The staff app has no list of notices.
        if (giver.GymId is { } gymId && person.Role is UserRole.Trainee or UserRole.Trainer)
            _events.Enqueue(new FirstPasswordGivenIntegrationEvent(person.Id, gymId, DateTime.UtcNow));

        await _unitOfWork.SaveChangesAsync(cancellationToken);
        // They tried the lost one until they were told to wait: the new one works at once.
        await _tries.ForgetAsync(person.Email.Value, cancellationToken);
        return new GivenFirstPassword(person.Email.Value, password.Text);
    }
}
