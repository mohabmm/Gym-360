using GymApp.Common.Presentation;
using GymApp.Modules.Nutrition.Application.Diets;
using GymApp.Modules.Nutrition.Application.DTOs;
using MediatR;
using Microsoft.AspNetCore.Http;

namespace GymApp.Modules.Nutrition.Presentation.Endpoints;

/// <summary>
/// A coach's own diet templates, and giving one to several clients at once. The coach and the gym
/// come from the token, so a coach only ever reaches their own.
/// </summary>
internal sealed class DietTemplateEndpoints : IEndpoint
{
    internal sealed record ShareRequest(List<SharedClientInput> Clients);

    private const string One = "diet-templates/{id:guid}";

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        var coach = app.MapGroup("api/v1/nutrition").RequireAuthorization("trainer").WithTags("Nutrition – diet templates");
        MapTemplates(coach);
        MapSharing(coach);
    }

    private static void MapTemplates(RouteGroupBuilder coach)
    {
        coach.MapGet("diet-templates", (HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new ListDietTemplatesQuery(new DietCoach(gymId, coachId)), sender))
            .WithSummary("My diet templates, the last changed first")
            .Produces<ApiResponse<IReadOnlyList<DietTemplateDto>>>(StatusCodes.Status200OK);

        coach.MapGet(One, (Guid id, HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new GetDietTemplateQuery(Ref(gymId, coachId, id)), sender))
            .WithSummary("One of my diet templates with all its meals")
            .Produces<ApiResponse<MealPlanDetailDto>>(StatusCodes.Status200OK);

        coach.MapPost("diet-templates", (WrittenDietInput diet, HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new CreateDietTemplateCommand(new DietCoach(gymId, coachId), diet), sender))
            .WithSummary("Save a diet as a template of mine")
            .Produces<ApiResponse<MealPlanDetailDto>>(StatusCodes.Status200OK);

        coach.MapPut(One, (Guid id, WrittenDietInput diet, HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new ChangeDietTemplateCommand(Ref(gymId, coachId, id), diet), sender))
            .WithSummary("Change my template; plans already given from it stay as they are")
            .Produces<ApiResponse<MealPlanDetailDto>>(StatusCodes.Status200OK);

        coach.MapDelete(One, (Guid id, HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new DeleteDietTemplateCommand(Ref(gymId, coachId, id)), sender))
            .WithSummary("Delete my template; clients keep the plans given from it")
            .Produces<ApiResponse<Guid>>(StatusCodes.Status200OK);
    }

    private static void MapSharing(RouteGroupBuilder coach)
    {
        coach.MapGet($"{One}/preview", (Guid id, int calories, HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new PreviewDietTemplateQuery(Ref(gymId, coachId, id), calories), sender))
            .WithSummary("The template's week in the amounts for these daily calories")
            .Produces<ApiResponse<IReadOnlyList<MealPlanDayDto>>>(StatusCodes.Status200OK);

        coach.MapGet("diet-clients", (HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new ListDietClientsQuery(new DietCoach(gymId, coachId)), sender))
            .WithSummary("The clients I can give a diet to, with the plan each follows now")
            .Produces<ApiResponse<IReadOnlyList<DietClientDto>>>(StatusCodes.Status200OK);

        coach.MapPost($"{One}/share", (Guid id, ShareRequest request, HttpContext http, ISender sender) =>
            DietRequests.SendAsync(http, (gymId, coachId) => new ShareDietTemplateCommand(Ref(gymId, coachId, id), request.Clients), sender))
            .WithSummary("Give each of these clients a copy sized for them (they are notified): all of them or none")
            .Produces<ApiResponse<SharedDietDto>>(StatusCodes.Status200OK);
    }

    private static DietTemplateRef Ref(Guid gymId, Guid coachId, Guid id) => new(new DietCoach(gymId, coachId), id);
}
