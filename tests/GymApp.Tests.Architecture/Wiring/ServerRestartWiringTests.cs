using System.Text.RegularExpressions;
using FluentAssertions;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// The host restarted by itself on 30 Dec 2026. The parts without a restart rule stayed off: no
/// sign-in on any app, and no database copy that night.
/// </summary>
public sealed class ServerRestartWiringTests
{
    [Theory]
    [InlineData("gymapp-api")]
    [InlineData("gymapp-db")]
    [InlineData("gymapp-redis")]
    [InlineData("gymapp-rabbitmq")]
    [InlineData("gymapp-speech")]
    [InlineData("gym-360-admin-web")]
    [InlineData("gym-360-staff-web")]
    public void Every_part_of_the_server_starts_again_after_the_host_restarts(string service) =>
        Services()[service].Should().Contain("    restart: unless-stopped\n");

    [Fact]
    public void A_new_part_of_the_server_is_checked_too() => Services().Should().HaveCount(7);

    // A log without a limit grows until the disk is full, and then the database stops.
    [Fact]
    public void No_part_of_the_server_can_fill_the_disk_with_its_log()
    {
        Compose().Should().Contain("x-logging: &logging\n").And.Contain("    max-size: \"10m\"\n    max-file: \"5\"\n");
        Services().Values.Should().OnlyContain(service => service.Contains("    logging: *logging\n"));
    }

    // Developer, the edition before it, may not serve real customers.
    [Fact]
    public void The_database_runs_on_the_edition_that_is_free_for_real_customers() =>
        Services()["gymapp-db"].Should().Contain("      - MSSQL_PID=${MSSQL_PID:-Express}\n").And.NotContain("MSSQL_PID=Developer");

    private static string Compose()
    {
        var root = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(root.FullName, "docker-compose.yml")))
            root = root.Parent!;
        return File.ReadAllText(Path.Combine(root.FullName, "docker-compose.yml"));
    }

    private static Dictionary<string, string> Services()
    {
        var services = Regex.Match(Compose(), @"^services:\n(.*?)^\w", RegexOptions.Multiline | RegexOptions.Singleline).Groups[1].Value;
        return Regex.Matches(services, @"^  ([\w-]+):\n(.*?)(?=^  [\w-]+:\n|\z)", RegexOptions.Multiline | RegexOptions.Singleline)
            .ToDictionary(match => match.Groups[1].Value, match => match.Groups[2].Value);
    }
}
