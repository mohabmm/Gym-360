using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Commands.LinkRegisteredTrainer;

internal sealed class LinkRegisteredTrainerCommandHandler : ICommandHandler<LinkRegisteredTrainerCommand, RegisteredTrainer>
{
    private readonly IUserRepository _users;
    private readonly TrainerEnrolment _enrolment;

    public LinkRegisteredTrainerCommandHandler(IUserRepository users, TrainerEnrolment enrolment)
    {
        _users = users;
        _enrolment = enrolment;
    }

    public async Task<Result<RegisteredTrainer>> Handle(LinkRegisteredTrainerCommand request, CancellationToken cancellationToken)
    {
        // A member's or an owner's account is not named here: only that there is no such coach.
        var coach = await FindAsync(request.Contact.Trim(), cancellationToken);
        if (coach is not { Role: UserRole.Trainer, Status: UserStatus.Active or UserStatus.PendingVerification })
            return Result.Failure<RegisteredTrainer>(UserErrors.RegisteredCoachNotFound);

        var linked = await _enrolment.LinkAsync(coach, request.GymId, cancellationToken);
        return linked.IsFailure
            ? Result.Failure<RegisteredTrainer>(linked.Error)
            : Result.Success(new RegisteredTrainer(coach.Id, coach.FirstName, coach.LastName));
    }

    private async Task<User?> FindAsync(string contact, CancellationToken cancellationToken)
    {
        if (contact.Contains('@'))
        {
            var email = Email.Create(contact);
            return email.IsSuccess ? await _users.GetByEmailAsync(email.Value, cancellationToken) : null;
        }

        var phone = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(contact));
        return phone.IsSuccess ? await _users.GetByPhoneAsync(phone.Value, cancellationToken) : null;
    }
}
