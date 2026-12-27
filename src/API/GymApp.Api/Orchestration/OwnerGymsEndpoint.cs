using System.Security.Claims;
using GymApp.Common.Application.Tenancy;
using GymApp.Common.Infrastructure.Tenancy.Provisioning;
using GymApp.Common.Presentation;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Api.Orchestration;

internal sealed class OwnerGymsEndpoint : IEndpoint
{
    internal sealed record Request(Guid GymId, Guid OwnerId, string Name, string Slug);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        app.MapPost("api/v1/owners/{ownerId:guid}/gyms", OpenAsync)
        .WithTags("Tenancy")
        .WithSummary("Provision a new gym for an owner (allocates per-gym schemas)")
        .WithDescription("Allocates the next sequential SchemaPrefix (g{N}), creates the per-gym schemas, and inserts a row in gyms_registry. Owner/Admin only.")
        .RequireAuthorization("gym_owner_or_admin");
    }

    private static async Task<IResult> OpenAsync(
        Guid ownerId, Request request, HttpContext http, IGymProvisioningService provisioning)
    {
        if (request.OwnerId != ownerId)
            return Results.BadRequest(new { error = "OwnerId in body does not match route." });

        if (!MayOpenGymFor(http.User, ownerId))
            return Results.Forbid();

        var registration = await provisioning.ProvisionAsync(
            new GymProvisioningRequest(request.GymId, ownerId, request.Name, request.Slug), http.RequestAborted);

        return Results.Ok(new
        {
            registration.GymId,
            registration.OwnerId,
            registration.Name,
            registration.Slug,
            registration.SchemaPrefix,
            registration.SequentialNumber,
            registration.Status,
            registration.CreatedAt
        });
    }

    /// <summary>An owner opens gyms for themselves only (named by their owner record or their user id); an admin for anyone.</summary>
    private static bool MayOpenGymFor(ClaimsPrincipal caller, Guid ownerId) =>
        caller.IsAdminOrAbove()
        || new[] { "ownerId", ClaimTypes.NameIdentifier, "sub" }
            .Any(type => Guid.TryParse(caller.FindFirstValue(type), out var id) && id == ownerId);
}
