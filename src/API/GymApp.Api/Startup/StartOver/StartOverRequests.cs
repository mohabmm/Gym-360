namespace GymApp.Api.Startup.StartOver;

internal static class StartOverRequests
{
    /// <summary>
    /// The owner's request of 31 December 2026: his own test member and test coach go, with everything
    /// tied to them, so he can walk the first day of a gym from the start. Done once, and over after a day: this file can go in the next change.
    /// </summary>
    private static readonly StartOverRequest NewYear2027 = new(
        "start-over-2026-12-31",
        new DateTime(2026, 12, 31, 13, 33, 0, DateTimeKind.Utc),
        new AccountMark("Trainee", "DA055A83A1E4AD6FC54CAAEE0A8E195A", "D5BCE17E33ACA489D7BA9DF6A84688F545244CD30909B6EF715E9CB64157131F"),
        new AccountMark("Trainer", "3470EBF2A5E68A35CC3C6B21BAF2C2C5", "859D38790E00706477160BB10372BB64D2159F0337D953EA5249B0A7B554F997"));

    public static void AddStartOverRequests(this WebApplicationBuilder builder) =>
        builder.Services.AddSingleton(NewYear2027);
}
