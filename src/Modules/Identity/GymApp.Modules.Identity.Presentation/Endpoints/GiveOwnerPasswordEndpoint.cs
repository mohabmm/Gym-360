using GymApp.Common.Presentation;
using GymApp.Modules.Identity.Application.Commands.GiveFirstPassword;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Identity.Presentation.Endpoints;

/// <summary>A gym's owner has nobody above them at the gym: the super admin helps them.</summary>
internal sealed class GiveOwnerPasswordEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/admin/users/{userId:guid}/first-password", HandleAsync)
            .WithTags("Admin", "Identity")
            .WithSummary("Give a gym's owner a new password (super admin)")
            .WithDescription("For an owner who lost their password. Makes a new random one, returned once as `initialPassword`; the old one and every signed-in device stop working, and the owner is asked to choose their own at the next sign-in. Returns 404 for anybody who is not a gym owner: the gym's own people help the rest.")
            .Produces<ApiResponse<GivenPasswordResponse>>(StatusCodes.Status200OK)
            .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
            .Produces<ApiResponse<object>>(StatusCodes.Status401Unauthorized)
            .Produces<ApiResponse<object>>(StatusCodes.Status403Forbidden)
            .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound)
            .RequireAuthorization("super_admin");
    }

    private static async Task<IResult> HandleAsync(Guid userId, HttpContext http, ISender sender)
    {
        if (!UserContext.TryGetUserId(http, out var adminId))
            return Results.Unauthorized();

        var giver = new PasswordGiver(adminId, PasswordGiverRank.SuperAdmin, GymId: null);
        return GivenPasswordResponse.Answer(userId, await sender.Send(new GiveFirstPasswordCommand(userId, giver, Email: null), http.RequestAborted));
    }
}
