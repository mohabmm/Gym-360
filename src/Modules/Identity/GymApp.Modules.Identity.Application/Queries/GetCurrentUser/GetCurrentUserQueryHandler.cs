using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Commands.Login;
using GymApp.Modules.Identity.Application.DTOs;
using GymApp.Modules.Identity.Domain.Errors;
using GymApp.Modules.Identity.Domain.Repositories;

namespace GymApp.Modules.Identity.Application.Queries.GetCurrentUser;

/// <summary>"Who am I": the same answer as at sign-in, read again.</summary>
internal sealed class GetCurrentUserQueryHandler : IQueryHandler<GetCurrentUserQuery, UserResponse>
{
    private readonly IUserRepository _userRepository;
    private readonly LoginUserResponseBuilder _userResponse;

    public GetCurrentUserQueryHandler(IUserRepository userRepository, LoginUserResponseBuilder userResponse)
    {
        _userRepository = userRepository;
        _userResponse = userResponse;
    }

    public async Task<Result<UserResponse>> Handle(GetCurrentUserQuery request, CancellationToken cancellationToken)
    {
        var user = await _userRepository.GetByIdAsync(request.UserId, cancellationToken);
        return user is null
            ? Result.Failure<UserResponse>(UserErrors.NotFound(request.UserId))
            : Result.Success(await _userResponse.BuildAsync(user, cancellationToken));
    }
}
