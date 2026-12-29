using GymApp.Common.Application.Messaging;
using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Identity.Shared;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Commands.RecordCheckIn;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;

namespace GymApp.Tests.Application.Gyms;

public class RecordCheckInCommandHandlerTests
{
    private readonly IGymRepository _gymRepository = Substitute.For<IGymRepository>();
    private readonly ICheckInRepository _checkInRepository = Substitute.For<ICheckInRepository>();
    private readonly IGymMemberDirectory _memberDirectory = Substitute.For<IGymMemberDirectory>();
    private readonly IGymMemberRepository _gymMemberRepository = Substitute.For<IGymMemberRepository>();
    private readonly IGymsUnitOfWork _unitOfWork = Substitute.For<IGymsUnitOfWork>();
    private readonly IUserProfileLookup _userProfileLookup = Substitute.For<IUserProfileLookup>();
    private readonly IDateTimeProvider _clock = Substitute.For<IDateTimeProvider>();
    private readonly RecordCheckInCommandHandler _sut;

    public RecordCheckInCommandHandlerTests()
    {
        _gymMemberRepository.GetAsync(Arg.Any<Guid>(), Arg.Any<Guid>(), Arg.Any<CancellationToken>())
            .Returns((GymMember?)null);
        _userProfileLookup.GetProfileAsync(Arg.Any<Guid>(), Arg.Any<CancellationToken>())
            .Returns((UserProfileInfo?)null);
        _clock.UtcNow.Returns(_ => DateTime.UtcNow);
        _sut = new RecordCheckInCommandHandler(
            _gymRepository,
            new CheckInEligibilityChecker(_memberDirectory, _gymMemberRepository, _checkInRepository, _clock),
            new CheckInRecorder(_checkInRepository, Substitute.For<IIntegrationEventPublisher>()),
            _userProfileLookup,
            _unitOfWork);
    }

    private static Gym CreateActiveGym()
    {
        var address = new Address("123 Main St", "Cairo", "Cairo", "Egypt", "12345", null, null);
        var contact = new ContactInfo("gym@example.com", "+201234567890", null);
        var gymCode = GymCode.Generate();
        var gym = Gym.Create(
            Guid.NewGuid(),
            new GymDetails
            {
                Name = "Test Gym",
                Description = "Description",
                Address = address,
                ContactInfo = contact,
                GymCode = gymCode
            });
        gym.Approve();
        return gym;
    }

    // The gym's roster holds exactly the given members: check-in is only for people on it.
    private Gym GivenActiveGym(Guid gymId, params Guid[] memberIds)
    {
        var gym = CreateActiveGym();
        foreach (var memberId in memberIds)
            gym.AddMember(new MemberId(memberId)).IsSuccess.Should().BeTrue();

        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>()).Returns(gym);
        return gym;
    }

    private async Task AssertHandleFailsWith(RecordCheckInCommand command, GymApp.Common.Domain.Error expected)
    {
        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsFailure.Should().BeTrue();
        result.Error.Code.Should().Be(expected.Code);
    }

    [Fact]
    public async Task Handle_ValidCheckIn_ReturnsSuccess()
    {
        // Arrange
        var gymId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        GivenActiveGym(gymId, memberId);
        _checkInRepository.GetLatestForMemberAsync(gymId, memberId, Arg.Any<CancellationToken>())
            .Returns((CheckIn?)null);

        var command = new RecordCheckInCommand(gymId, "QR", null, null, memberId, null);

        // Act
        var result = await _sut.Handle(command, CancellationToken.None);

        // Assert
        result.IsSuccess.Should().BeTrue();
        result.Value.Success.Should().BeTrue();
        result.Value.CheckInId.Should().NotBeNull();
        await _checkInRepository.Received(1).AddAsync(
            Arg.Is<CheckIn>(c => c.MemberId == memberId && c.Method == CheckInMethod.QR), Arg.Any<CancellationToken>());
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    // The screen at the door greets the member by name.
    [Fact]
    public async Task Handle_KnownMember_AnswersWithTheirNameAndTheGyms()
    {
        var (gymId, memberId) = (Guid.NewGuid(), Guid.NewGuid());
        GivenActiveGym(gymId, memberId);
        _userProfileLookup.GetProfileAsync(memberId, Arg.Any<CancellationToken>())
            .Returns(new UserProfileInfo { Id = memberId, Email = "a@x.com", FirstName = "Ahmed", LastName = "Ali", ProfilePhotoUrl = "a.jpg", Role = "Trainee", Status = "Active" });

        var result = await _sut.Handle(
            new RecordCheckInCommand(gymId, "manual", null, null, memberId, null), CancellationToken.None);

        (result.Value.MemberName, result.Value.MemberPhotoUrl, result.Value.GymName).Should().Be(("Ahmed Ali", "a.jpg", "Test Gym"));
    }

    [Fact]
    public async Task Handle_FrozenMembership_IsRefusedAtTheDoor()
    {
        var (gymId, memberId) = (Guid.NewGuid(), Guid.NewGuid());
        GivenActiveGym(gymId, memberId);
        var frozen = GymMember.Create(gymId, memberId, "M-1", null);
        frozen.Freeze();
        _gymMemberRepository.GetAsync(gymId, memberId, Arg.Any<CancellationToken>()).Returns(frozen);

        await AssertHandleFailsWith(new RecordCheckInCommand(gymId, "QR", null, null, memberId, null), GymErrors.MemberFrozen);
        await _checkInRepository.DidNotReceiveWithAnyArgs().AddAsync(default!, default);
    }

    [Theory]
    [InlineData("Telepathy")]
    [InlineData("99")]
    public async Task Handle_UnknownMethod_IsRefused(string method)
    {
        var (gymId, memberId) = (Guid.NewGuid(), Guid.NewGuid());
        GivenActiveGym(gymId, memberId);

        await AssertHandleFailsWith(new RecordCheckInCommand(gymId, method, null, null, memberId, null), GymErrors.InvalidCheckIn);
    }

    [Fact]
    public async Task Handle_GymNotFound_ReturnsFailure()
    {
        // Arrange
        var gymId = Guid.NewGuid();
        _gymRepository.GetByIdAsync(gymId, Arg.Any<CancellationToken>())
            .Returns((Gym?)null);

        var command = new RecordCheckInCommand(gymId, "QR", null, null, Guid.NewGuid(), null);

        // Act + Assert
        await AssertHandleFailsWith(command, GymErrors.NotFound);
    }

    [Fact]
    public async Task Handle_NoMemberIdProvided_ReturnsInvalidCheckIn()
    {
        // Arrange
        var gymId = Guid.NewGuid();
        GivenActiveGym(gymId);

        var command = new RecordCheckInCommand(gymId, "QR", null, null, null, null);

        // Act + Assert
        await AssertHandleFailsWith(command, GymErrors.InvalidCheckIn);
    }

    [Fact]
    public async Task Handle_QrTokenResolvesToMember_ReturnsSuccess()
    {
        var gymId = Guid.NewGuid();
        var resolvedMemberId = Guid.NewGuid();
        GivenActiveGym(gymId, resolvedMemberId);
        _memberDirectory.FindMemberIdByNumberAsync(gymId, "M-42", Arg.Any<CancellationToken>())
            .Returns(resolvedMemberId);
        _checkInRepository.GetLatestForMemberAsync(gymId, resolvedMemberId, Arg.Any<CancellationToken>())
            .Returns((CheckIn?)null);

        var command = new RecordCheckInCommand(gymId, "QR", "M-42", null, null, null);

        var result = await _sut.Handle(command, CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
        await _memberDirectory.Received(1).FindMemberIdByNumberAsync(gymId, "M-42", Arg.Any<CancellationToken>());
        await _checkInRepository.Received(1).AddAsync(
            Arg.Is<CheckIn>(c => c.MemberId == resolvedMemberId),
            Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task Handle_QrTokenUnresolvable_ReturnsInvalidCheckIn()
    {
        var gymId = Guid.NewGuid();
        GivenActiveGym(gymId);
        _memberDirectory.FindMemberIdByNumberAsync(gymId, "UNKNOWN", Arg.Any<CancellationToken>())
            .Returns((Guid?)null);

        var command = new RecordCheckInCommand(gymId, "QR", "UNKNOWN", null, null, null);

        await AssertHandleFailsWith(command, GymErrors.InvalidCheckIn);
    }

    [Fact]
    public async Task Handle_DuplicateCheckInToday_ReturnsFailure()
    {
        // Arrange
        var gymId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        GivenActiveGym(gymId, memberId);

        var existingCheckIn = CheckIn.Create(gymId, memberId, CheckInMethod.QR);
        _checkInRepository.GetLatestForMemberAsync(gymId, memberId, Arg.Any<CancellationToken>())
            .Returns(existingCheckIn);

        var command = new RecordCheckInCommand(gymId, "QR", null, null, memberId, null);

        // Act + Assert
        await AssertHandleFailsWith(command, GymErrors.DuplicateCheckIn);
    }

    // "Already checked in today" is the gym's (Cairo) day. Using the UTC date, a member in at
    // 01:00 Cairo was let in a second time after 02:00, and one in at 23:30 was refused at 00:30.
    public sealed record LocalDayCase(DateTime LastCheckInUtc, DateTime NowUtc, bool ExpectDuplicate);

    public static TheoryData<LocalDayCase> LocalDayCases => new()
    {
        // Winter (UTC+2): 01:00 and 02:30 Cairo on the 15th are different UTC dates, same gym day.
        new LocalDayCase(
            new DateTime(2026, 1, 14, 23, 0, 0, DateTimeKind.Utc),
            new DateTime(2026, 1, 15, 0, 30, 0, DateTimeKind.Utc),
            ExpectDuplicate: true),
        // Winter: 23:30 Cairo on the 14th, then 00:30 Cairo on the 15th: same UTC date, new gym day.
        new LocalDayCase(
            new DateTime(2026, 1, 14, 21, 30, 0, DateTimeKind.Utc),
            new DateTime(2026, 1, 14, 22, 30, 0, DateTimeKind.Utc),
            ExpectDuplicate: false),
        // Summer (UTC+3): 00:30 and 03:30 Cairo on the 15th.
        new LocalDayCase(
            new DateTime(2026, 7, 14, 21, 30, 0, DateTimeKind.Utc),
            new DateTime(2026, 7, 15, 0, 30, 0, DateTimeKind.Utc),
            ExpectDuplicate: true),
        // Summer: 23:30 Cairo on the 14th, then 00:30 Cairo on the 15th.
        new LocalDayCase(
            new DateTime(2026, 7, 14, 20, 30, 0, DateTimeKind.Utc),
            new DateTime(2026, 7, 14, 21, 30, 0, DateTimeKind.Utc),
            ExpectDuplicate: false),
    };

    [Theory]
    [MemberData(nameof(LocalDayCases))]
    public async Task Handle_DuplicateCheckIn_IsJudgedByTheGymsLocalDay(LocalDayCase c)
    {
        var gymId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        GivenActiveGym(gymId, memberId);

        var existingCheckIn = CheckIn.Create(gymId, memberId, CheckInMethod.QR);
        typeof(CheckIn).GetProperty(nameof(CheckIn.CheckedInAt))!.SetValue(existingCheckIn, c.LastCheckInUtc);
        _checkInRepository.GetLatestForMemberAsync(gymId, memberId, Arg.Any<CancellationToken>())
            .Returns(existingCheckIn);
        _clock.UtcNow.Returns(c.NowUtc);

        var result = await _sut.Handle(
            new RecordCheckInCommand(gymId, "QR", null, null, memberId, null), CancellationToken.None);

        result.IsSuccess.Should().Be(!c.ExpectDuplicate);
        if (c.ExpectDuplicate)
            result.Error.Code.Should().Be(GymErrors.DuplicateCheckIn.Code);
    }

    // A removed member keeps their member number (it comes back if they are added again), so
    // before the fix the number, the QR code and the bare id all went on checking them in.
    [Theory]
    [InlineData(CheckInMethod.MemberNumber)]
    [InlineData(CheckInMethod.QR)]
    [InlineData(CheckInMethod.Manual)]
    public async Task Handle_MemberRemovedFromGym_IsRefused(CheckInMethod method)
    {
        var gymId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        var gym = GivenActiveGym(gymId, memberId);
        gym.RemoveMember(new MemberId(memberId)).IsSuccess.Should().BeTrue();
        _memberDirectory.FindMemberIdByNumberAsync(gymId, "M-42", Arg.Any<CancellationToken>())
            .Returns(memberId);

        await AssertHandleFailsWith(CheckInBy(method, gymId, memberId), GymErrors.MemberNotOnRoster);
        await _checkInRepository.DidNotReceive().AddAsync(Arg.Any<CheckIn>(), Arg.Any<CancellationToken>());
    }

    // The three ways the desk identifies someone: the typed member number, the scanned QR code
    // (it carries the member number) and the bare member id.
    private static RecordCheckInCommand CheckInBy(CheckInMethod method, Guid gymId, Guid memberId) => method switch
    {
        CheckInMethod.MemberNumber => new RecordCheckInCommand(gymId, "MemberNumber", null, "M-42", null, null),
        CheckInMethod.QR => new RecordCheckInCommand(gymId, "QR", "M-42", null, null, null),
        _ => new RecordCheckInCommand(gymId, "Manual", null, null, memberId, null),
    };

    [Fact]
    public async Task Handle_MemberAddedBackAfterRemoval_ChecksInAgain()
    {
        var gymId = Guid.NewGuid();
        var memberId = Guid.NewGuid();
        var gym = GivenActiveGym(gymId, memberId);
        gym.RemoveMember(new MemberId(memberId));
        gym.AddMember(new MemberId(memberId)).IsSuccess.Should().BeTrue();

        var result = await _sut.Handle(
            new RecordCheckInCommand(gymId, "QR", null, null, memberId, null), CancellationToken.None);

        result.IsSuccess.Should().BeTrue();
    }
}
