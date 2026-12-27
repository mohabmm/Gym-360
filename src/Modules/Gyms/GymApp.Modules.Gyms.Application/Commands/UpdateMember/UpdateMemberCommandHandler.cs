using GymApp.Modules.Identity.Shared;
using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;

namespace GymApp.Modules.Gyms.Application.Commands.UpdateMember;

internal sealed class UpdateMemberCommandHandler : ICommandHandler<UpdateMemberCommand>
{
    private readonly IGymMemberRepository _memberRepository;
    private readonly IUserProfileUpdater _profileUpdater;
    private readonly IGymsUnitOfWork _unitOfWork;

    public UpdateMemberCommandHandler(
        IGymMemberRepository memberRepository,
        IUserProfileUpdater profileUpdater,
        IGymsUnitOfWork unitOfWork)
    {
        _memberRepository = memberRepository;
        _profileUpdater = profileUpdater;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result> Handle(UpdateMemberCommand request, CancellationToken cancellationToken)
    {
        var member = await _memberRepository.GetAsync(request.GymId, request.MemberId, cancellationToken);
        if (member is null)
            return Result.Failure(GymErrors.MemberNotFound);

        if (request.Section is not null)
            member.SetSection(request.Section);

        // A refused phone stops here, before anything is saved: the edit used to answer 200
        // and silently keep the old number.
        var profileError = await UpdateProfileAsync(request, cancellationToken);
        if (profileError is not null)
            return Result.Failure(profileError);

        _memberRepository.Update(member);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success();
    }

    private async Task<Error?> UpdateProfileAsync(UpdateMemberCommand request, CancellationToken cancellationToken)
    {
        // First and last name are either both parsed from Name or both null.
        var (firstName, lastName) = SplitName(request.Name);
        var profileChanges = new UserProfileChanges(firstName, lastName, request.Phone);
        if (!profileChanges.HasAny)
            return null;

        return await _profileUpdater.UpdateAsync(request.MemberId, profileChanges, cancellationToken) switch
        {
            UserProfileUpdateOutcome.InvalidPhone => GymErrors.MemberPhoneInvalid,
            UserProfileUpdateOutcome.PhoneTaken => GymErrors.MemberPhoneTaken,
            UserProfileUpdateOutcome.UserNotFound => GymErrors.MemberNotFound,
            _ => null
        };
    }

    private static (string? FirstName, string? LastName) SplitName(string? name)
    {
        if (string.IsNullOrWhiteSpace(name))
            return (null, null);

        var parts = name.Trim().Split(' ', 2);
        return (parts[0], parts.Length > 1 ? parts[1] : "");
    }
}
