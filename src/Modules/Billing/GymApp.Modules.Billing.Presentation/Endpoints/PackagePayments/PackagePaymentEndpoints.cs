using GymApp.Common.Application.FeatureFlags;
using GymApp.Common.Presentation;
using GymApp.Common.Presentation.FeatureFlags;
using GymApp.Modules.Billing.Application.Commands.PackagePayments;
using GymApp.Modules.Billing.Application.Queries.PackagePayments;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace GymApp.Modules.Billing.Presentation.Endpoints.PackagePayments;

/// <summary>
/// The money of one package, for everyone at the desk. Part of selling packages (pt.packages): a gym
/// that keeps its income reports (gym.finance) switched off still has to write down who paid.
/// </summary>
internal sealed class PackagePaymentEndpoints : IEndpoint
{
    private const string Url = "api/v1/billing/packages/{packageId:guid}/payments";

    internal sealed record ReceiveRequest(Guid PaymentId, decimal Amount, string PaymentMethod, decimal? PaidBefore = null);

    internal sealed record CorrectRequest(string Reason, decimal? Amount = null, string? PaymentMethod = null, Guid? PaymentId = null);

    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        ForTheDesk(app.MapGet(Url, HistoryAsync))
            .WithSummary("What was written down about a package's money")
            .WithDescription("Newest first, with who wrote it. A cancelled payment stays in the list with its reason.")
            .Produces<ApiResponse<IReadOnlyList<PackagePaymentDto>>>();

        ForTheDesk(app.MapPost(Url, ReceiveAsync))
            .WithSummary("Write down money received for a package")
            .WithDescription("All that is owed or a part of it. `paymentId` is given by the app: sent again, it is the same money. `paidBefore` is what the page showed as paid; 409 when that changed since.")
            .Produces<ApiResponse<Guid>>(StatusCodes.Status201Created)
            .Produces<ApiResponse<object>>(StatusCodes.Status409Conflict);

        ForTheDesk(app.MapPost(Url + "/{paymentId:guid}/correct", CorrectAsync))
            .WithSummary("Put right a payment written down wrongly")
            .WithDescription("The payment is cancelled with the reason and stays in the history. With `amount`, `paymentMethod` and a new `paymentId`, what was really received takes its place.")
            .Produces<ApiResponse<Guid>>();
    }

    private static RouteHandlerBuilder ForTheDesk(RouteHandlerBuilder route) => route
        .RequireAuthorization("gym_staff")
        .RequireFeature(FeatureKeys.PtPackages)
        .WithTags("Billing")
        .Produces<ApiResponse<object>>(StatusCodes.Status400BadRequest)
        .Produces<ApiResponse<object>>(StatusCodes.Status404NotFound);

    private static async Task<IResult> HistoryAsync(Guid packageId, HttpContext http, ISender sender)
    {
        if (GymContext.Resolve(http) is not { } gymId)
            return GymContext.Required();

        var result = await sender.Send(new GetPackagePaymentsQuery(gymId, packageId));
        return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
    }

    private static async Task<IResult> ReceiveAsync(Guid packageId, ReceiveRequest request, HttpContext http, ISender sender)
    {
        if (PackageOf(http, packageId) is not { } package)
            return GymContext.Required();

        var money = new MoneyReceived(request.PaymentId, request.Amount, request.PaymentMethod);
        var result = await sender.Send(new ReceivePackageMoneyCommand(package, money, request.PaidBefore));
        return result.IsSuccess
            ? ApiResults.Created(result.Value, $"api/v1/billing/packages/{packageId}/payments")
            : ApiResults.Problem(result.Error);
    }

    private static async Task<IResult> CorrectAsync(
        [AsParameters] PaymentAddress address, CorrectRequest request, HttpContext http, ISender sender)
    {
        if (PackageOf(http, address.PackageId) is not { } package)
            return GymContext.Required();

        var instead = request.Amount is { } amount
            ? new MoneyReceived(request.PaymentId ?? Guid.Empty, amount, request.PaymentMethod ?? string.Empty)
            : null;
        var result = await sender.Send(new CorrectPackagePaymentCommand(package, address.PaymentId, request.Reason, instead));
        return result.IsSuccess ? ApiResults.Ok(result.Value) : ApiResults.Problem(result.Error);
    }

    internal sealed record PaymentAddress(Guid PackageId, Guid PaymentId);

    private static PackageAtTheDesk? PackageOf(HttpContext http, Guid packageId) =>
        GymContext.Resolve(http) is { } gymId && UserContext.TryGetUserId(http, out var staffId)
            ? new PackageAtTheDesk(gymId, packageId, staffId)
            : null;
}
