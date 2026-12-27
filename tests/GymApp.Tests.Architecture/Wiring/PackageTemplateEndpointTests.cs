using System.Text;
using FluentAssertions;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Application.Commands.PackageTemplates;
using Microsoft.AspNetCore.Http;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>
/// A package's "valid for N days" could be changed but never removed. The app asks for the removal
/// with clearValidity, which has to get from the request body to the command.
/// </summary>
public class PackageTemplateEndpointTests : BaseTest
{
    [Theory]
    [InlineData("""{ "clearValidity": true }""", true)]
    [InlineData("{}", false)]
    public async Task Update_passes_the_apps_wish_to_remove_the_validity_on(string body, bool expected)
    {
        var endpoints = new EndpointCaller(GetAssembly("Billing", "Presentation"), "UpdatePackageTemplateEndpoint");
        UpdatePackageTemplateCommand? sent = null;
        endpoints.Sender.Send(Arg.Do<UpdatePackageTemplateCommand>(c => sent = c), Arg.Any<CancellationToken>())
            .Returns(Result.Success());

        await endpoints.CallAsync(
            "PUT api/v1/billing/package-templates/{id:guid}",
            Callers.Staff(Guid.NewGuid()),
            request => WriteJson(request, body));

        sent.Should().NotBeNull();
        sent!.ClearValidity.Should().Be(expected);
    }

    private static void WriteJson(HttpRequest request, string body)
    {
        var bytes = Encoding.UTF8.GetBytes(body);
        request.RouteValues["id"] = Guid.NewGuid().ToString();
        request.ContentType = "application/json";
        request.ContentLength = bytes.Length;
        request.Body = new MemoryStream(bytes);
    }
}
