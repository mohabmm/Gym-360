using System.Text;
using FluentAssertions;
using GymApp.Common.Domain;
using GymApp.Modules.Progress.Application.Commands.ChangeProgressPhotoDate;
using GymApp.Modules.Progress.Application.DTOs;
using Microsoft.AspNetCore.Http;

namespace GymApp.Tests.Architecture.Wiring;

/// <summary>The app sends the corrected day of a photo as {"date":"yyyy-MM-dd"}, for the signed-in member only.</summary>
public sealed class PhotoDayEndpointTests : BaseTest
{
    [Fact]
    public async Task The_day_reaches_the_photo_as_the_signed_in_member()
    {
        var endpoints = new EndpointCaller(GetAssembly("Progress", "Presentation"), "ProgressPhotoFileEndpoints");
        ChangeProgressPhotoDateCommand? asked = null;
        endpoints.Sender.Send(Arg.Do<ChangeProgressPhotoDateCommand>(c => asked = c), Arg.Any<CancellationToken>())
            .Returns(Result.Failure<ProgressPhotoDto>(new Error("Test.Stub", "Reached the application layer.")));
        var (member, photo) = (Guid.NewGuid(), Guid.NewGuid());

        await endpoints.CallAsync("PUT api/v1/progress/photos/{photoId:guid}/date", Callers.Member(member), request =>
        {
            var body = Encoding.UTF8.GetBytes("""{"date":"2026-09-03"}""");
            request.RouteValues["photoId"] = photo.ToString();
            request.ContentType = "application/json";
            request.ContentLength = body.Length;
            request.Body = new MemoryStream(body);
        });

        asked.Should().Be(new ChangeProgressPhotoDateCommand(member, photo, new DateOnly(2026, 9, 3)));
    }
}
