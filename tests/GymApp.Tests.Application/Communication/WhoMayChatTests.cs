using GymApp.Common.Application.Abstractions;
using GymApp.Common.Domain;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Commands.CreateConversation;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Errors;
using GymApp.Modules.Communication.Domain.Repositories;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Shared;

namespace GymApp.Tests.Application.Communication;

/// <summary>Members are private to each other: a member writes to a coach or the gym, never to another member.</summary>
public sealed class WhoMayChatTests
{
    private readonly Guid _gym = Guid.NewGuid();
    private readonly Guid _member = Guid.NewGuid();
    private readonly Guid _other = Guid.NewGuid();
    private readonly IConversationRepository _chats = Substitute.For<IConversationRepository>();

    private Task<Result<Guid>> OpenAsync(UserRole otherRole)
    {
        var users = Substitute.For<IUserProfileLookup>();
        users.GetProfilesAsync(default!, default).ReturnsForAnyArgs(new Dictionary<Guid, UserProfileInfo>
        {
            [_member] = Profile(_member, UserRole.Trainee),
            [_other] = Profile(_other, otherRole),
        });
        return new CreateConversationCommandHandler(_chats, Substitute.For<ICommunicationUnitOfWork>(), Substitute.For<IChatNotifier>(), users)
            .Handle(new CreateConversationCommand(_gym, _member, _other), default);
    }

    private static UserProfileInfo Profile(Guid id, UserRole role) =>
        new() { Id = id, Email = "a@example.com", FirstName = "A", LastName = "B", Role = role.ToRoleClaim(), Status = "active" };

    [Fact]
    public async Task A_member_cannot_open_a_chat_with_another_member()
    {
        (await OpenAsync(UserRole.Trainee)).Error.Should().Be(CommunicationErrors.MemberToMemberChat);

        await _chats.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Theory]
    [InlineData(UserRole.Trainer)]
    [InlineData(UserRole.GymStaff)]
    [InlineData(UserRole.GymOwner)]
    public async Task A_member_writes_to_the_coach_and_the_gym(UserRole role)
    {
        (await OpenAsync(role)).IsSuccess.Should().BeTrue();

        await _chats.Received(1).AddAsync(Arg.Is<Conversation>(c => c.IsParticipant(_member) && c.IsParticipant(_other)), Arg.Any<CancellationToken>());
    }
}
