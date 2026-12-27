using GymApp.Common.Domain;
using GymApp.Modules.Gyms.Domain.Enums;

namespace GymApp.Modules.Gyms.Application.Commands.AddStaff;

/// <summary>The name of a job at the gym as the apps send it.</summary>
internal static class StaffRoleName
{
    public static Result<StaffRoleType> Read(string name) =>
        Enum.TryParse<StaffRoleType>(name, ignoreCase: true, out var role) && Enum.IsDefined(role)
            ? Result.Success(role)
            : Result.Failure<StaffRoleType>(new Error("Gyms.InvalidRole", "The specified staff role is invalid."));
}
