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
            c => c.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainer }));
        var saraPhone = AccountSeed.NewPhone();
        var sheet = new ImportSheet()
            .Member(new("7824", "Sara", "0" + saraPhone[3..], "sara@example.com") { JoinedAt = new DateTime(2024, 3, 1) })
            .Member(new("7825", "Hoda", AccountSeed.NewPhone()))
            .Payment(new("7824", 1500, "05/12/2026"))
            .Sessions(new("7824", "0" + coach.PhoneNumber.Value[3..], Total: 10, Remaining: 4))
            .InBody(new("7824", new DateTime(2026, 12, 1), 68.5));

        var job = await ImportAsync(sheet.AsUpload());

        Outcome(job).Should().Be(("Completed", 5, 0));
        var roster = await RosterOfAsync(2);
        var sara = roster["7824"];
        (sara.GetProperty("firstName").GetString(), sara.GetProperty("phoneNumber").GetString(), sara.GetProperty("section").GetString())
            .Should().Be(("Sara", saraPhone, "Womens"));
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
            m => m.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainee, MemberNumber = "0001" }));
        var elsewhere = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee,
            m => m.LinkToGym(new() { GymId = Guid.NewGuid(), Role = UserRole.Trainee, MemberNumber = "77" }));
        var phone = AccountSeed.NewPhone();
        var sheet = new ImportSheet()
            .Member(new("10", "Good", phone))
            .Member(new("11", "No phone", "12"))
            .Member(new("0001", "Somebody else", AccountSeed.NewPhone()))
            .Member(new("12", "Other gym", elsewhere.PhoneNumber.Value))
            .Member(new("13", "Same phone", phone))
            .Payment(new("0001", 900))
            .Payment(new("99", 100))
            .Payment(new("10", 300, "last week"))
            .Sessions(new("10", "01000000000", 10, 10));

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

    // Every word we could not read was kept as "man" without telling anybody.
    [Fact]
    public async Task A_member_with_an_unclear_cell_still_arrives_and_the_cell_is_in_the_error_file()
    {
        var known = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainee, _ => { });
        var sheet = new ImportSheet()
            .Member(new("1", "Sara", AccountSeed.NewPhone()) { Gender = "إناث", Born = "٢٠/٥/١٩٩٨" })
            .Member(new("2", "Noor", AccountSeed.NewPhone()) { Gender = "kids" })
            .Member(new("3", "Hoda", AccountSeed.NewPhone()) { JoinedAt = "last summer", Gender = null })
            .Member(new("4", "Has an account", known.PhoneNumber.Value) { Gender = "kids" });

        var job = await ImportAsync(sheet.AsUpload());

        Outcome(job).Should().Be(("CompletedWithErrors", 4, 2));
        var errors = await ErrorLinesAsync(job);
        errors.Should().Contain(e => e.StartsWith("\"Members\",3,\"Gender\"") && e.Contains("kids"));
        errors.Should().Contain(e => e.StartsWith("\"Members\",4,\"JoinedAt\"") && e.Contains("last summer"));
        var roster = await RosterOfAsync(4);
        var sara = await AccountSeed.FindAsync(Factory.Services, roster["1"].GetProperty("memberId").GetGuid());
        (sara!.Gender, sara.DateOfBirth).Should().Be((Gender.Female, new DateTime(1998, 5, 20)));
    }

    // "Sold last week" passed for today, so an old package showed as sold on the day of the upload.
    [Fact]
    public async Task Money_and_session_rows_with_a_hole_in_them_are_in_the_error_file_not_guessed()
    {
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer, c => c.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainer }));
        ImportSheet.SessionsRow Sold(string number, int? total, int? left) => new(number, "0" + coach.PhoneNumber.Value[3..], total, left);
        var sheet = new ImportSheet()
            .Member(new("10", "Good", AccountSeed.NewPhone()))
            .Payment(new("", 300))
            .Payment(new("10", 0))
            .Sessions(Sold("10", 10, 4) with { SoldAt = "last week" })
            .Sessions(Sold("10", 10, left: null))
            .Sessions(Sold("", 10, 4))
            .Sessions(Sold("10", 0, 0))
            .Sessions(Sold("10", 20, 5) with { SoldAt = new DateTime(2026, 11, 2) })
            .Sessions(Sold("10", 20, 5) with { SoldAt = new DateTime(2026, 11, 2) });

        var job = await ImportAsync(sheet.AsUpload());

        var errors = await ErrorLinesAsync(job);
        errors.Should().Contain(e => e.StartsWith("\"Payments\",2,\"MemberNumber\""));
        errors.Should().Contain(e => e.StartsWith("\"Payments\",3,\"Amount\""));
        errors.Should().Contain(e => e.StartsWith("\"Sessions\",2") && e.Contains("last week"));
        errors.Should().Contain(e => e.StartsWith("\"Sessions\",3") && e.Contains("RemainingSessions"), "nobody knows how many sessions are left");
        errors.Should().Contain(e => e.StartsWith("\"Sessions\",4,\"MemberNumber\""));
        errors.Should().Contain(e => e.StartsWith("\"Sessions\",5,\"TotalSessions\""));
        errors.Should().Contain(e => e.StartsWith("\"Sessions\",7") && e.Contains("same as row 6"));
        Outcome(job).Should().Be(("CompletedWithErrors", 2, 7));
    }

    // A gym that corrects a few rows often uploads the whole sheet again: its money and its members'
    // sessions were doubled.
    [Fact]
    public async Task A_sheet_uploaded_twice_adds_its_money_and_packages_once()
    {
        var coach = await AccountSeed.CreateAsync(Factory.Services, UserRole.Trainer,
            c => c.LinkToGym(new() { GymId = _gymId, Role = UserRole.Trainer }));
        var coachPhone = "0" + coach.PhoneNumber.Value[3..];
        var saraPhone = AccountSeed.NewPhone();
        ImportSheet Sheet() => new ImportSheet()
            .Member(new("7824", "Sara", saraPhone))
            .Payment(new("7824", 1500, "05/12/2026"))
            .Payment(new("7824", 300))
            .Payment(new("7824", 1500, "05/11/2026", Receipt: $"R-{_gymId:N}"[..20]))
            .Sessions(new("7824", coachPhone, Total: 10, Remaining: 4))
            .Sessions(new("7824", coachPhone, Total: 10, Remaining: 10) { SoldAt = new DateTime(2026, 6, 1) });
        Outcome(await ImportAsync(Sheet().AsUpload())).Should().Be(("Completed", 6, 0));
        var sara = (await RosterOfAsync(1))["7824"].GetProperty("memberId").GetGuid();
        await EventuallyListAsync($"api/v1/billing/members/{sara}/payments", 3);
        await EventuallyListAsync($"api/v1/billing/packages?memberId={sara}", 2);

        var again = await ImportAsync(Sheet().Payment(new("7824", 250, "06/12/2026")).AsUpload());

        Outcome(again).Should().Be(("CompletedWithErrors", 2, 5), "the member is known, and one payment is new");
        (await ErrorLinesAsync(again)).Should().HaveCount(5).And.OnlyContain(e => e.Contains("already imported"));
        (await EventuallyListAsync($"api/v1/billing/members/{sara}/payments", 4))
            .Select(p => p.GetProperty("amount").GetDecimal()).Should().BeEquivalentTo(new[] { 1500m, 300m, 1500m, 250m });
        (await EventuallyListAsync($"api/v1/billing/packages?memberId={sara}", 2)).Should().HaveCount(2);
    }

    // A receipt number belongs to one payment. The second one was dropped after the import had said "Completed".
    [Fact]
    public async Task A_receipt_number_used_twice_is_in_the_error_file()
    {
        var (used, once) = ($"A-{_gymId:N}"[..20], $"B-{_gymId:N}"[..20]);
        var phone = AccountSeed.NewPhone();
        await ImportAsync(new ImportSheet().Member(new("1", "Sara", phone)).Payment(new("1", 700, "01/12/2026", used)).AsUpload());
        var sara = (await RosterOfAsync(1))["1"].GetProperty("memberId").GetGuid();
        await EventuallyListAsync($"api/v1/billing/members/{sara}/payments", 1);

        var job = await ImportAsync(new ImportSheet()
            .Payment(new("1", 800, "02/12/2026", used.ToLowerInvariant()))
            .Payment(new("1", 100, "03/12/2026", once))
            .Payment(new("1", 200, "04/12/2026", once))
            .Payment(new("1", 50, "05/12/2026"))
            .Payment(new("1", 50, "05/12/2026"))
            .Payment(new("1", 60, "05/12/2026", new string('9', 51)))
            .AsUpload());

        Outcome(job).Should().Be(("CompletedWithErrors", 2, 4));
        var errors = await ErrorLinesAsync(job);
        errors.Should().OnlyContain(e => e.Contains("\"ReceiptNumber\""));
        errors.Should().Contain(e => e.StartsWith("\"Payments\",2,") && e.Contains("already belongs to another payment"));
        errors.Should().Contain(e => e.StartsWith("\"Payments\",4,") && e.Contains("is already on row 3"));
        errors.Should().Contain(e => e.StartsWith("\"Payments\",6,") && e.Contains("the same as row 5"));
        errors.Should().Contain(e => e.StartsWith("\"Payments\",7,") && e.Contains("at most 50"));
        (await EventuallyListAsync($"api/v1/billing/members/{sara}/payments", 3))
            .Select(p => p.GetProperty("amount").GetDecimal()).Should().BeEquivalentTo(new[] { 700m, 100m, 50m });
    }

    [Fact]
    public async Task Two_members_with_one_family_email_both_arrive()
    {
        var email = $"family-{Guid.NewGuid():N}@example.com";

        await ImportAsync(new ImportSheet()
            .Member(new("1", "Sara", AccountSeed.NewPhone(), email))
            .Member(new("2", "Hoda", AccountSeed.NewPhone(), email))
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
        var job = await ImportAsync(new ImportSheet().Payment(new("404", 10)).AsUpload());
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
