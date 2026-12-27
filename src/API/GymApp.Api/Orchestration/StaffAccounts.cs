using GymApp.Common.Domain;
using GymApp.Common.Presentation;
using GymApp.Modules.Gyms.Application.Commands.AddStaff;
using GymApp.Modules.Gyms.Application.Queries.CanJoinGym;
using GymApp.Modules.Identity.Application.Commands.AdminUsers;
using MediatR;

namespace GymApp.Api.Orchestration;

internal sealed record NewStaffRequest(
    string Email,
    string Password,
    string FirstName,
    string LastName,
    string? Phone = null,
    string? StaffSubRole = null);

internal sealed record NewStaffResponse(Guid UserId);

/// <summary>Makes a staff account and gives it its job at the gym, for the owner and for the platform's admin.</summary>
internal static class StaffAccounts
{
    public static async Task<IResult> CreateAsync(Guid gymId, NewStaffRequest request, ISender sender, CancellationToken ct)
    {
        var role = string.IsNullOrWhiteSpace(request.StaffSubRole) ? "Receptionist" : request.StaffSubRole;
        var created = await CreateAsync(gymId, request, role, sender, ct);
        return created.IsFailure
            ? ApiResults.Problem(created.Error)
            : ApiResults.Created(new NewStaffResponse(created.Value), $"api/v1/gyms/{gymId}/staff");
    }

    private static async Task<Result<Guid>> CreateAsync(
        Guid gymId, NewStaffRequest request, string role, ISender sender, CancellationToken ct)
    {
        // Before the account: one made first could sign in to the gym that then had no seat for it.
        var allowed = await sender.Send(new CanAddStaffQuery(gymId, role), ct);
        if (allowed.IsFailure)
            return Result.Failure<Guid>(allowed.Error);

        var created = await sender.Send(
            new CreateGymStaffCommand(gymId, request.Email, request.Password, request.FirstName, request.LastName, request.Phone), ct);
        if (created.IsFailure)
            return created;

        var added = await sender.Send(new AddStaffCommand(gymId, created.Value, role), ct);
        return added.IsFailure ? Result.Failure<Guid>(added.Error) : created;
    }
}
