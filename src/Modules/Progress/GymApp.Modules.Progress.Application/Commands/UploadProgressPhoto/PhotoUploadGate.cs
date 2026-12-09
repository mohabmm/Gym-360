using GymApp.Common.Application.Errors;
using GymApp.Common.Domain;
using GymApp.Modules.Billing.Shared;
using GymApp.Modules.Progress.Domain;
using GymApp.Modules.Progress.Domain.Repositories;

namespace GymApp.Modules.Progress.Application.Commands.UploadProgressPhoto;

/// <summary>Progress photos on for the gym's plan, and the member under the plan's photo limit.</summary>
internal static class PhotoUploadGate
{
    private const string FeatureCode = "progress_photos";

    public static async Task<Error> CheckAsync(
        IGymPlanService planService,
        IProgressPhotoRepository photos,
        (Guid UserId, Guid GymId) member,
        CancellationToken cancellationToken)
    {
        if (!await planService.IsFeatureEnabledAsync(member.GymId, FeatureCode, cancellationToken))
        {
            var currentPlan = await planService.GetPlanCodeAsync(member.GymId, cancellationToken);
            return PlanErrors.FeatureNotAvailable(FeatureCode, currentPlan, "Pro");
        }

        var limit = await planService.GetPhotoLimitPerMemberAsync(member.GymId, cancellationToken);
        var count = await photos.GetCountAsync(member.UserId, member.GymId, cancellationToken);
        return limit > 0 && count >= limit ? ProgressErrors.PhotoLimitReached : Error.None;
    }
}
