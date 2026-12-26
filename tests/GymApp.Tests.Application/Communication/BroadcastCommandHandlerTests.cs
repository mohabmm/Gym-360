using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Communication.Application.Abstractions;
using GymApp.Modules.Communication.Application.Commands.Broadcast;
using GymApp.Modules.Communication.Domain.Entities;
using GymApp.Modules.Communication.Domain.Repositories;

namespace GymApp.Tests.Application.Communication;

/// <summary>
/// The broadcast route is for coaches and takes the recipient ids from the request body. Before
/// the fix the handler wrote to every id it was given, so a coach could message any member of
/// any coach (or anyone at all) by sending their id.
/// </summary>
public class BroadcastCommandHandlerTests
{
    private static readonly Guid GymId = Guid.NewGuid();
    private static readonly Guid CoachId = Guid.NewGuid();

    private readonly IConversationRepository _conversations = Substitute.For<IConversationRepository>();
    private readonly ICommunicationUnitOfWork _unitOfWork = Substitute.For<ICommunicationUnitOfWork>();
    private readonly ITrainerAssignmentLookup _assignments = Substitute.For<ITrainerAssignmentLookup>();
    private readonly List<Conversation> _created = new();
    private readonly BroadcastCommandHandler _sut;

    public BroadcastCommandHandlerTests()
    {
        _conversations.AddAsync(Arg.Do<Conversation>(_created.Add), Arg.Any<CancellationToken>())
            .Returns(Task.CompletedTask);
        _sut = new BroadcastCommandHandler(_conversations, _unitOfWork, _assignments);
    }

    private void CoachHasClients(params Guid[] clientIds) =>
        _assignments.GetClientsForTrainerAsync(CoachId, GymId, Arg.Any<CancellationToken>())
            .Returns(clientIds);

    private Task<GymApp.Common.Domain.Result> Broadcast(params Guid[] recipientIds) =>
        _sut.Handle(new BroadcastCommand(GymId, CoachId, "Gym is closed on Friday", recipientIds.ToList()),
            CancellationToken.None);

    private IEnumerable<Guid> Recipients() =>
        _created.Select(c => c.ParticipantIds.Single(p => p != CoachId));

    [Fact]
    public async Task Handle_MixOfOwnClientsAndStrangers_WritesOnlyToOwnClients()
    {
        var (clientA, clientB, stranger) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        CoachHasClients(clientA, clientB);

        var result = await Broadcast(clientA, stranger, clientB);

        result.IsSuccess.Should().BeTrue();
        Recipients().Should().BeEquivalentTo(new[] { clientA, clientB });
        _created.Should().OnlyContain(c => c.Messages.Count == 1);
        await _conversations.DidNotReceive()
            .GetByParticipantsAsync(GymId, CoachId, stranger, Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_NoRecipientIsTheCoachsClient_SendsNothingAndFails()
    {
        CoachHasClients(Guid.NewGuid());

        var result = await Broadcast(Guid.NewGuid(), Guid.NewGuid());

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be("Communication.NoBroadcastRecipients");
        _created.Should().BeEmpty();
        await _unitOfWork.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_SameClientListedTwice_GetsTheMessageOnce()
    {
        var client = Guid.NewGuid();
        CoachHasClients(client);

        var result = await Broadcast(client, client);

        result.IsSuccess.Should().BeTrue();
        Recipients().Should().Equal(client);
    }
}
