using FluentAssertions;
using GymApp.Api.Orchestration;
using GymApp.Common.Application.Exceptions;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Application.Commands.AddMember;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Identity.Application.Commands.LinkMemberToGym;
using MediatR;
using Microsoft.Extensions.DependencyInjection;
using NSubstitute;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// The desk adds a new member in two steps, and a notice sent after the first does the second as well.
/// When both did it at the same moment reception read "already a member of another gym" about someone
/// who had just been added, and never saw their first password.
/// </summary>
public sealed class DeskMembershipTests
{
    private readonly ISender _sender = Substitute.For<ISender>();

    private Task<Result<string>> JoinAsync()
    {
        var numbers = Substitute.For<IGymMemberDirectory>();
        numbers.GetMemberNumberAsync(default, default, default).ReturnsForAnyArgs("0078");
        var services = new ServiceCollection()
            .AddSingleton(_sender).AddSingleton(Substitute.For<ITenantContextAccessor>()).BuildServiceProvider();
        var desk = new DeskMembership(numbers, services.GetRequiredService<IServiceScopeFactory>(), Substitute.For<ITenantContext>());
        return desk.JoinAsync(new(Guid.NewGuid(), Guid.NewGuid(), Section: null), default);
    }

    private static Func<NSubstitute.Core.CallInfo, Result> Clash => _ => throw new ConflictException("Clash", "Somebody was first.");

    public DeskMembershipTests()
    {
        _sender.Send(Arg.Any<AddMemberCommand>(), default).ReturnsForAnyArgs(Result.Success());
        _sender.Send(Arg.Any<LinkMemberToGymCommand>(), default).ReturnsForAnyArgs(Result.Success());
    }

    [Fact]
    public async Task A_clash_while_linking_the_account_is_tried_again()
    {
        _sender.Send(Arg.Any<LinkMemberToGymCommand>(), Arg.Any<CancellationToken>()).Returns(Clash, _ => Result.Success());

        (await JoinAsync()).Value.Should().Be("0078");
    }

    [Fact]
    public async Task A_clash_that_does_not_go_away_is_said_out_loud()
    {
        _sender.Send(Arg.Any<LinkMemberToGymCommand>(), Arg.Any<CancellationToken>()).Returns(Clash);

        await FluentActions.Awaiting(JoinAsync).Should().ThrowAsync<ConflictException>();
    }

    [Fact]
    public async Task Someone_the_gym_refuses_is_not_linked()
    {
        var full = new Error("Plan.LimitExceeded", "Full");
        _sender.Send(Arg.Any<AddMemberCommand>(), Arg.Any<CancellationToken>()).Returns(Result.Failure(full));

        (await JoinAsync()).Error.Should().Be(full);
        await _sender.DidNotReceive().Send(Arg.Any<LinkMemberToGymCommand>(), Arg.Any<CancellationToken>());
    }
}
