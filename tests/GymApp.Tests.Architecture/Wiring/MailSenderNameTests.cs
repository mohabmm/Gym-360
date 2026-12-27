using FluentAssertions;
using Microsoft.Extensions.Configuration;

namespace GymApp.Tests.Architecture.Wiring;

public class MailSenderNameTests
{
    // Code mails arrived from "GymApp"; the product people know is "Gym 360". The API's
    // appsettings.json is copied next to the tests with the API itself.
    [Fact]
    public void Code_mails_are_sent_in_the_name_of_Gym_360()
    {
        var settings = new ConfigurationBuilder()
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile("appsettings.json")
            .Build();

        settings["Otp:Smtp:FromName"].Should().Be("Gym 360");
    }
}
