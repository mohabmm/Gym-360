using System.Net;
using System.Net.Sockets;
using System.Text;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Infrastructure.Services;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

namespace GymApp.Tests.Integration.Identity;

/// <summary>
/// The code really leaves by mail, to the right person, with the sign-in and sender the server is
/// set up with. A small mail server on this computer takes the letter.
/// </summary>
public sealed class OtpSenderTests
{
    private static readonly OtpMessage Message =
        new("member@example.com", "482913", OtpPurpose.PasswordReset, TimeSpan.FromMinutes(15));

    private static OtpSender Sender(Dictionary<string, string?> settings) =>
        new(new ConfigurationBuilder().AddInMemoryCollection(settings).Build(), NullLogger<OtpSender>.Instance);

    private static Dictionary<string, string?> Smtp(int port) => new()
    {
        ["Otp:Provider"] = "smtp",
        ["Otp:Smtp:Host"] = "127.0.0.1",
        ["Otp:Smtp:Port"] = port.ToString(),
        ["Otp:Smtp:UseSsl"] = "false",
        ["Otp:Smtp:Username"] = "desk",
        ["Otp:Smtp:Password"] = "secret",
        ["Otp:Smtp:From"] = "codes@gym360.test",
        ["Otp:Smtp:FromName"] = "First Gym"
    };

    [Fact]
    public async Task The_code_is_mailed_to_the_person_who_asked()
    {
        using var server = new OneLetterMailServer();

        await Sender(Smtp(server.Port)).SendAsync(Message);

        var letter = await server.LetterAsync();
        letter.Commands.Should().Contain("MAIL FROM:<codes@gym360.test>").And.Contain("RCPT TO:<member@example.com>");
        letter.Commands.Should().Contain(c => c.StartsWith("AUTH"), "the mail server only takes letters from someone it knows");
        letter.Body.Should().Contain("First Gym").And.Contain("482913").And.Contain("text/html");
    }

    [Fact]
    public async Task Without_a_mail_server_address_it_says_so_instead_of_pretending_the_code_was_sent()
    {
        var settings = Smtp(1);
        settings.Remove("Otp:Smtp:Host");

        await FluentActions.Awaiting(() => Sender(settings).SendAsync(Message))
            .Should().ThrowAsync<InvalidOperationException>().WithMessage("*Otp:Smtp:Host*");
    }

    private sealed record Letter(List<string> Commands, string Body);

    /// <summary>Speaks just enough of the mail protocol to receive one letter.</summary>
    private sealed class OneLetterMailServer : IDisposable
    {
        private readonly TcpListener _listener = new(IPAddress.Loopback, 0);
        private readonly Task<Letter> _letter;

        public OneLetterMailServer()
        {
            _listener.Start();
            _letter = ReceiveAsync();
        }

        public int Port => ((IPEndPoint)_listener.LocalEndpoint).Port;

        public Task<Letter> LetterAsync() => _letter.WaitAsync(TimeSpan.FromSeconds(20));

        public void Dispose() => _listener.Stop();

        private async Task<Letter> ReceiveAsync()
        {
            using var client = await _listener.AcceptTcpClientAsync();
            await using var stream = client.GetStream();
            using var reader = new StreamReader(stream, Encoding.ASCII);
            await using var writer = new StreamWriter(stream, Encoding.ASCII) { AutoFlush = true, NewLine = "\r\n" };

            var letter = new Letter(new List<string>(), string.Empty);
            await writer.WriteLineAsync("220 ready");
            while (await reader.ReadLineAsync() is { } line && !line.StartsWith("QUIT"))
            {
                letter.Commands.Add(line);
                if (line == "DATA")
                    return letter with { Body = await ReadBodyAsync(reader, writer) };
                await writer.WriteLineAsync(AnswerTo(line));
            }

            return letter;
        }

        private static string AnswerTo(string command) => command switch
        {
            _ when command.StartsWith("EHLO") => "250-hello\r\n250 AUTH LOGIN",
            _ when command.StartsWith("AUTH") => "334 UGFzc3dvcmQ6",
            _ when command.StartsWith("MAIL") || command.StartsWith("RCPT") => "250 ok",
            _ => "235 signed in"
        };

        private static async Task<string> ReadBodyAsync(StreamReader reader, StreamWriter writer)
        {
            await writer.WriteLineAsync("354 go on");
            var body = new StringBuilder();
            while (await reader.ReadLineAsync() is { } line && line != ".")
                body.AppendLine(line);
            await writer.WriteLineAsync("250 taken");
            return Decode(body.ToString());
        }

        // The mail client writes an HTML body in base64 when it holds more than plain ASCII.
        private static string Decode(string raw)
        {
            var parts = raw.ReplaceLineEndings("\n").Split("\n\n", 2);
            var isBase64 = parts[0].Contains("base64", StringComparison.OrdinalIgnoreCase);
            return parts[0] + (isBase64 ? Encoding.UTF8.GetString(Convert.FromBase64String(parts[1])) : parts[1]);
        }
    }
}
