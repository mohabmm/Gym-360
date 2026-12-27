using System.Net;
using System.Text;
using System.Text.Json;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Enums;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Tests.Integration.Abstractions;

namespace GymApp.Tests.Integration.Gyms;

/// <summary>
/// A gym moving to Gym 360 uploads one Excel file with its members, payments, sold packages and
/// InBody readings (founder decision Q35). From the upload to what reception, the coach and the
/// member see afterwards. Rows that can't be used must be in the error file: a member or money
/// that is left out without a word is worse than an error.
/// </summary>
public sealed class DataImportIntegrationTests : BaseIntegrationTest
{
    private Guid _gymId;
    private HttpClient _desk = default!;

    public DataImportIntegrationTests(IntegrationTestWebAppFactory factory)
        : base(factory) { }

    public override async Task InitializeAsync()
    {
        _gymId = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        _desk = CreateStaffClient(gymId: _gymId);
        _desk.DefaultRequestHeaders.Add("X-Gym-Id", _gymId.ToString());
    }

    private string Imports(string rest = "") => $"api/v1/gyms/{_gymId}/imports{rest}";

    /// <summary>Uploads the file, waits for the background job and returns its final state.</summary>
    private async Task<JsonElement> ImportAsync(MultipartFormDataContent upload)
    {
        var jobId = (await (await _desk.PostAsync(Imports(), upload)).DataAsync(HttpStatusCode.Created)).GetGuid();
        JsonElement job = default;
        await ApiCalls.EventuallyAsync(async () =>
        {
            job = await _desk.GetDataAsync(Imports($"/{jobId}"));
            return job.GetProperty("status").GetString() is not ("Pending" or "Processing");
        }, "the background job finishes the import");
        return job;
    }

    private static (string? Status, int Ok, int Failed) Outcome(JsonElement job) =>
        (job.GetProperty("status").GetString(), job.GetProperty("successCount").GetInt32(), job.GetProperty("failureCount").GetInt32());

    private async Task<string[]> ErrorLinesAsync(JsonElement job)
    {
        var csv = await _desk.GetStringAsync(Imports($"/{job.GetProperty("id").GetGuid()}/errors.csv"));
        return csv.Split('\n', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)[1..];
    }

    /// <summary>The gym's member list, once it holds the expected number of people.</summary>
    private async Task<Dictionary<string, JsonElement>> RosterOfAsync(int count)
    {
        var items = new List<JsonElement>();
        await ApiCalls.EventuallyAsync(async () =>
        {
            var page = await _desk.GetDataAsync($"api/v1/gyms/{_gymId}/members?page=1&pageSize=50");
            items = page.GetProperty("items").EnumerateArray().ToList();
            return items.Count >= count;
        }, $"the member list shows the {count} imported members");
        return items.ToDictionary(m => m.GetProperty("memberNumber").GetString()!);
    }

    private async Task<List<JsonElement>> EventuallyListAsync(string url, int count)
    {
        var rows = new List<JsonElement>();
        await ApiCalls.EventuallyAsync(async () =>
        {
            rows = (await _desk.GetDataAsync(url)).EnumerateArray().ToList();
            return rows.Count >= count;
        }, $"{url} shows {count}");
        return rows;
    }

    [Fact]
    public async Task The_whole_sheet_arrives_members_money_packages_and_InBody()
    {
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer,
            c => c.LinkToGym(_gymId, UserRole.Trainer, null, null));
        var saraPhone = AccountSeed.NewPhone();
        var sheet = new ImportSheet()
            .Member("7824", "Sara", "0" + saraPhone[3..], "sara@example.com", new DateTime(2024, 3, 1))
            .Member("7825", "Hoda", AccountSeed.NewPhone())
            .Payment("7824", 1500, "05/12/2026")
            .Sessions("7824", "0" + coach.PhoneNumber.Value[3..], total: 10, remaining: 4)
            .InBody("7824", new DateTime(2026, 12, 1), 68.5);

        var job = await ImportAsync(sheet.AsUpload());

        Outcome(job).Should().Be(("Completed", 5, 0));
        var roster = await RosterOfAsync(2);
        var sara = roster["7824"];
        (sara.GetProperty("firstName").GetString(), sara.GetProperty("phoneNumber").GetString(), sara.GetProperty("section").GetString())
            .Should().Be(("Sara", saraPhone, "Ladies"));
        sara.GetProperty("joinedAt").GetDateTime().Should().Be(new DateTime(2024, 3, 1), "a member since 2024 is not a new member");
        var saraId = sara.GetProperty("memberId").GetGuid();

        var payment = (await EventuallyListAsync($"api/v1/billing/members/{saraId}/payments", 1)).Should().ContainSingle().Subject;
        payment.GetProperty("amount").GetDecimal().Should().Be(1500);
        payment.GetProperty("paidAt").GetDateTime().Should().Be(new DateTime(2026, 12, 5), "05/12 in Egypt is 5 December");

        var package = (await EventuallyListAsync($"api/v1/billing/packages?memberId={saraId}", 1)).Should().ContainSingle().Subject;
        (package.GetProperty("trainerId").GetGuid(), package.GetProperty("totalSessions").GetInt32(), package.GetProperty("remainingSessions").GetInt32())
            .Should().Be((coach.Id, 10, 4));

        // The kiosk knows the number the member has always used.
        await _desk.PostAsync($"api/v1/gyms/{_gymId}/check-in", new { method = "MemberNumber", memberNumber = "7824" })
            .ShouldBeAsync(HttpStatusCode.Created);
    }

    [Fact]
    public async Task Rows_that_would_be_lost_or_land_on_the_wrong_person_are_in_the_error_file()
    {
        var taken = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee,
            m => m.LinkToGym(_gymId, UserRole.Trainee, null, "0001"));
        var elsewhere = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee,
            m => m.LinkToGym(Guid.NewGuid(), UserRole.Trainee, null, "77"));
        var phone = AccountSeed.NewPhone();
        var sheet = new ImportSheet()
            .Member("10", "Good", phone)
            .Member("11", "No phone", "12")
            .Member("0001", "Somebody else", AccountSeed.NewPhone())
            .Member("12", "Other gym", elsewhere.PhoneNumber.Value)
            .Member("13", "Same phone", phone)
            .Payment("0001", 900)
            .Payment("99", 100)
            .Payment("10", 300, "last week")
            .Sessions("10", "01000000000", 10, 10);

        var job = await ImportAsync(sheet.AsUpload());

        Outcome(job).Should().Be(("CompletedWithErrors", 1, 8));
        var errors = await ErrorLinesAsync(job);
        errors.Should().HaveCount(8);
        errors.Should().Contain(e => e.StartsWith("\"Members\",3,\"Phone\"") && e.Contains("not a phone number"));
        errors.Should().Contain(e => e.StartsWith("\"Members\",4,\"MemberNumber\"") && e.Contains("already belongs to another member"));
        errors.Should().Contain(e => e.StartsWith("\"Members\",5,\"Phone\"") && e.Contains("another gym"));
        errors.Should().Contain(e => e.StartsWith("\"Members\",6,\"Phone\"") && e.Contains("same phone"));
        errors.Should().Contain(e => e.StartsWith("\"Payments\",2,\"MemberNumber\""), "0001 is another member here: her account must not get this money");
        errors.Should().Contain(e => e.StartsWith("\"Payments\",3,\"MemberNumber\""), "nobody has number 99");
        errors.Should().Contain(e => e.StartsWith("\"Payments\",4") && e.Contains("last week"), "an unreadable day must not pass for today");
        errors.Should().Contain(e => e.StartsWith("\"Sessions\",2,\"TrainerPhone\""), "sold sessions with an unknown coach");

        (await RosterOfAsync(1)).Keys.Should().Equal("10");
        (await _desk.GetDataAsync($"api/v1/billing/members/{taken.Id}/payments")).GetArrayLength().Should().Be(0);
    }

    [Fact]
    public async Task Two_members_with_one_family_email_both_arrive()
    {
        var email = $"family-{Guid.NewGuid():N}@example.com";

        await ImportAsync(new ImportSheet()
            .Member("1", "Sara", AccountSeed.NewPhone(), email)
            .Member("2", "Hoda", AccountSeed.NewPhone(), email)
            .AsUpload("Odoo"));

        var roster = await RosterOfAsync(2);
        roster["1"].GetProperty("email").GetString().Should().Be(email);
        roster["2"].GetProperty("email").GetString().Should().EndWith("@gymapp.local", "one address signs in to one account");
    }

    [Fact]
    public async Task A_file_that_is_not_Excel_fails_with_a_reason_and_stays_in_the_list()
    {
        var job = await ImportAsync(ImportSheet.Upload(Encoding.UTF8.GetBytes("not a workbook")));

        job.GetProperty("status").GetString().Should().Be("Failed");
        job.GetProperty("failureReason").GetString().Should().NotBeNullOrWhiteSpace();
        (await _desk.GetDataAsync(Imports())).EnumerateArray().Should().ContainSingle()
            .Which.GetProperty("id").GetGuid().Should().Be(job.GetProperty("id").GetGuid());
        await _desk.GetAsync(Imports($"/{job.GetProperty("id").GetGuid()}/errors.csv")).ShouldBeAsync(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task Another_gym_can_not_read_the_import_or_its_error_file()
    {
        var job = await ImportAsync(new ImportSheet().Payment("404", 10).AsUpload());
        var jobId = job.GetProperty("id").GetGuid();
        var otherGym = (await GymSeed.ActiveGymAsync(Factory.Services)).Id;
        var otherDesk = CreateStaffClient(gymId: otherGym);

        await otherDesk.GetAsync($"api/v1/gyms/{otherGym}/imports/{jobId}").ShouldBeAsync(HttpStatusCode.NotFound);
        await otherDesk.GetAsync($"api/v1/gyms/{otherGym}/imports/{jobId}/errors.csv").ShouldBeAsync(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task An_upload_without_a_file_is_refused()
    {
        (await _desk.PostAsync(Imports(), new { }).ErrorCodeAsync()).Should().Be("DataImport.InvalidContentType");
        (await _desk.PostAsync(Imports(), new MultipartFormDataContent { { new StringContent("Excel"), "source" } }).ErrorCodeAsync())
            .Should().Be("DataImport.MissingFile");
    }

    [Fact]
    public async Task The_template_can_be_filled_in_and_uploaded_as_it_is()
    {
        var template = await _desk.GetByteArrayAsync("api/v1/gyms/imports/template.xlsx");

        var job = await ImportAsync(ImportSheet.Upload(template));

        Outcome(job).Should().Be(("Completed", 0, 0), "it has only the header rows");
    }

    [Fact]
    public async Task An_error_file_lost_with_an_old_release_is_said_to_be_gone()
    {
        var job = DataImportJob.Create(_gymId, Guid.NewGuid(), new DataImportFile
        {
            Source = DataImportSource.Excel, OriginalFileName = "members.xlsx", StoragePath = "old/members.xlsx", FileSizeBytes = 10
        });
        job.MarkProcessing();
        job.MarkCompleted(totalRows: 2, successCount: 1, failureCount: 1, errorReportPath: "errors/lost.csv");
        await GymSeed.SaveAsync(Factory.Services, job);

        (await _desk.GetAsync(Imports($"/{job.Id}/errors.csv")).ErrorCodeAsync()).Should().Be("Gyms.DataImportReportNotFound");
        await _desk.GetAsync(Imports($"/{Guid.NewGuid()}/errors.csv")).ShouldBeAsync(HttpStatusCode.NotFound);
    }
}
