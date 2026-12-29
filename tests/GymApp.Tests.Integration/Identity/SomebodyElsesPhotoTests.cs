using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Persistence;
using GymApp.Tests.Integration.Abstractions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// A picture's address opens for anyone, and the profile form sends an address back. Somebody could send
/// the address of another person's picture, and their next upload then deleted that person's file.
/// </summary>
public sealed class SomebodyElsesPhotoTests : BaseIntegrationTest
{
    private const string Profile = "api/v1/identity/profile";
    private static readonly byte[] Picture = [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];

    public SomebodyElsesPhotoTests(IntegrationTestWebAppFactory factory) : base(factory) { }

    /// <summary>A coach with a picture, at their own phone.</summary>
    private sealed record Coach(User Person, HttpClient Phone)
    {
        public string Photo { get; set; } = "";

        public async Task<string> UploadAsync()
        {
            var file = new ByteArrayContent(Picture);
            file.Headers.ContentType = new MediaTypeHeaderValue("image/jpeg");
            var answer = await Phone.PostAsync($"{Profile}/photo", new MultipartFormDataContent { { file, "file", "me.jpg" } });
            return Photo = (await answer.DataAsync()).GetProperty("photoUrl").GetString()!;
        }

        public Task SaveFormAsync(object form) => Phone.PutAsJsonAsync(Profile, form).ShouldBeAsync(HttpStatusCode.OK);

        public async Task<string?> PhotoOnProfileAsync() =>
            (await Phone.GetDataAsync(Profile)).GetProperty("profilePhotoUrl").GetString();
    }

    private async Task<Coach> CoachAsync()
    {
        var gymId = Guid.NewGuid();
        var person = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer, u => u.LinkToGym(new() { GymId = gymId, Role = UserRole.Trainer }));
        var coach = new Coach(person, CreateTrainerClient(person.Id, gymId));
        await coach.UploadAsync();
        return coach;
    }

    private Task ShouldOpenAsync(Coach coach, bool opens = true) =>
        HttpClient.GetAsync(coach.Photo).ShouldBeAsync(opens ? HttpStatusCode.OK : HttpStatusCode.NotFound);

    /// <summary>As it could be saved before the form was checked.</summary>
    private async Task AlreadyShowsAsync(Coach coach, Coach theirs)
    {
        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IdentityDbContext>().Users.Where(u => u.Id == coach.Person.Id)
            .ExecuteUpdateAsync(u => u.SetProperty(x => x.ProfilePhotoUrl, theirs.Photo));
    }

    [Theory]
    [InlineData("")]
    [InlineData("https://api.gym-365.cloud")]
    public async Task The_profile_form_does_not_take_another_persons_picture(string site)
    {
        var (karim, bassem) = (await CoachAsync(), await CoachAsync());

        await karim.SaveFormAsync(new { firstName = "Karim", profilePhotoUrl = site + bassem.Photo });

        (await karim.PhotoOnProfileAsync()).Should().Be(karim.Photo);
        await karim.UploadAsync();
        await ShouldOpenAsync(bassem);
    }

    // Phones not updated yet send the whole form back, with the address they read.
    [Fact]
    public async Task An_older_app_that_sends_its_own_picture_back_keeps_it_and_the_rest_is_saved()
    {
        var karim = await CoachAsync();

        await karim.SaveFormAsync(new { firstName = "Kareem", profilePhotoUrl = karim.Photo });

        (await karim.PhotoOnProfileAsync()).Should().Be(karim.Photo);
        (await karim.Phone.GetDataAsync(Profile)).GetProperty("firstName").GetString().Should().Be("Kareem");
        await ShouldOpenAsync(karim);
    }

    [Fact]
    public async Task A_new_picture_deletes_the_persons_own_old_one()
    {
        var karim = await CoachAsync();
        var before = karim with { };

        await karim.UploadAsync();

        await ShouldOpenAsync(before, opens: false);
        await ShouldOpenAsync(karim);
    }

    [Fact]
    public async Task Neither_a_new_picture_nor_a_deleted_account_takes_a_file_that_is_another_persons()
    {
        var (karim, omar, bassem) = (await CoachAsync(), await CoachAsync(), await CoachAsync());
        await AlreadyShowsAsync(karim, bassem);
        await AlreadyShowsAsync(omar, bassem);

        await karim.UploadAsync();
        await ShouldOpenAsync(bassem);

        using var scope = Factory.Services.CreateScope();
        await scope.ServiceProvider.GetRequiredService<IUserDataPurger>().PurgeAsync(omar.Person.Id);
        await ShouldOpenAsync(bassem);
    }
}
