using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.IntegrationEvents;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Application.Identity;

/// <summary>A gym moving to Gym 360 brings its members in an Excel sheet (founder decision Q35).</summary>
public class DataImportMemberIntegrationEventHandlerTests
{
    private static readonly Guid Gym = Guid.NewGuid();

    private readonly IUserRepository _users = Substitute.For<IUserRepository>();
    private readonly IIdentityUnitOfWork _unitOfWork = Substitute.For<IIdentityUnitOfWork>();

    private static DataImportMemberIntegrationEvent Row(string phone, string? email = "sara@example.com") =>
        new(Guid.NewGuid(), 2, Gym, "M-7", "Sara", "Adel", email, phone, null, "Female",
            new DateTime(2025, 1, 1), null, "29805200101234");

    private async Task<User?> ImportAsync(DataImportMemberIntegrationEvent row)
    {
        User? added = null;
        await _users.AddAsync(Arg.Do<User>(u => added = u), Arg.Any<CancellationToken>());
        await new DataImportMemberIntegrationEventHandler(
                _users, _unitOfWork, NullLogger<DataImportMemberIntegrationEventHandler>.Instance)
            .Handle(row, CancellationToken.None);
        return added;
    }

    // Egyptian sheets hold local numbers. "01001596189" was refused as invalid, so the member was
    // silently left out; Excel also drops the leading 0, and that spelling was stored as typed, so
    // reception could never find the member by phone.
    [Theory]
    [InlineData("01001596189")]
    [InlineData("1001596189")]
    [InlineData("0100 159 6189")]
    [InlineData("٠١٠٠١٥٩٦١٨٩")]
    [InlineData("+201001596189")]
    public async Task A_member_is_imported_whatever_way_the_sheet_writes_their_phone(string inSheet)
    {
        var member = await ImportAsync(Row(inSheet));

        member.Should().NotBeNull();
        member!.PhoneNumber.Value.Should().Be("+201001596189");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task The_new_member_belongs_to_the_gym_with_their_number_and_details()
    {
        var member = await ImportAsync(Row("+201001596189"));

        (member!.Role, member.Gender, member.NationalId).Should().Be((UserRole.Trainee, Gender.Female, "29805200101234"));
        member.Email.Value.Should().Be("sara@example.com");
        member.GymMemberships.Should().ContainSingle(m => m.IsActiveAs(Gym, UserRole.Trainee) && m.MemberNumber == "M-7");
    }

    // An Egyptian gym's sheet says «أنثى»: every woman in it was kept as a man.
    [Theory]
    [InlineData("female", Gender.Female)]
    [InlineData("F", Gender.Female)]
    [InlineData("أنثى", Gender.Female)]
    [InlineData(" انثي ", Gender.Female)]
    [InlineData("سيدة", Gender.Female)]
    [InlineData("إناث", Gender.Female)]
    [InlineData("انثى", Gender.Female)]
    [InlineData("مؤنث", Gender.Female)]
    [InlineData("آنسة", Gender.Female)]
    [InlineData("انسة", Gender.Female)]
    [InlineData("سيدات", Gender.Female)]
    [InlineData("بنت", Gender.Female)]
    [InlineData("Woman", Gender.Female)]
    [InlineData("women", Gender.Female)]
    [InlineData("girl", Gender.Female)]
    [InlineData("ذكر", Gender.Male)]
    [InlineData("m", Gender.Male)]
    [InlineData("", Gender.Male)]
    [InlineData("7", Gender.Male)]
    public async Task The_sheet_may_say_woman_or_man_in_arabic_or_with_one_letter(string inSheet, Gender expected) =>
        (await ImportAsync(Row("+201001596189") with { Gender = inSheet }))!.Gender.Should().Be(expected);

    // The birth day was read from the sheet and then dropped.
    [Fact]
    public async Task The_birth_day_in_the_sheet_is_kept() =>
        (await ImportAsync(Row("+201001596189") with { DateOfBirth = new DateTime(1998, 5, 20) }))!
            .DateOfBirth.Should().Be(new DateTime(1998, 5, 20));

    [Theory]
    [InlineData(null)]
    [InlineData("not an email")]
    public async Task A_member_without_a_real_email_is_still_imported(string? email)
    {
        var member = await ImportAsync(Row("+201001596189", email));

        member!.Email.Value.Should().StartWith("imported-").And.EndWith("@gymapp.local");
    }

    [Fact]
    public async Task Someone_who_already_has_an_account_is_joined_to_the_gym_not_created_again()
    {
        var existing = AdminUserManagementTestData.NewUser();
        _users.GetByPhoneAsync(PhoneNumber.Create("+201001596189").Value, Arg.Any<CancellationToken>()).Returns(existing);

        (await ImportAsync(Row("01001596189"))).Should().BeNull();

        existing.GymMemberships.Should().ContainSingle(m => m.IsActiveAt(Gym) && m.MemberNumber == "M-7");
        existing.NationalId.Should().Be("29805200101234", "it was missing, so the sheet fills it in");
        existing.FirstName.Should().Be("Mona", "the sheet never renames a person who has an account");
        await _unitOfWork.Received(1).SaveChangesAsync(Arg.Any<CancellationToken>());
    }

    [Fact]
    public async Task A_row_with_no_usable_phone_is_skipped()
    {
        (await ImportAsync(Row("12"))).Should().BeNull();

        await _unitOfWork.DidNotReceiveWithAnyArgs().SaveChangesAsync(default);
    }
}
