using System.Security.Claims;
using GymApp.Common.Presentation;
using GymApp.Modules.Scheduling.Application.Queries.GetSessionParticipants;
using MediatR;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;

namespace GymApp.Modules.Scheduling.Presentation.Endpoints;

/// <summary>Who may act on a <c>/scheduling/sessions/{sessionId}/…</c> endpoint.</summary>
internal enum SessionActor
{
    /// <summary>Only the session's own coach (start, confirm, complete, no-show, coach log).</summary>
    Coach,

    /// <summary>The session's coach or member, gym staff, or a platform admin (detail, cancel).</summary>
    ParticipantOrStaff,
}

/// <summary>
/// These endpoints used to require only a signed-in user, so a member could start or
/// complete any session (which takes a session off the package and credits the coach),
/// a coach could write the log or mark no-show on another coach's session, and anyone
/// could cancel or read someone else's session. The session's coach and member are read
/// once per request; a missing session is passed through so the handler answers 404.
/// </summary>
internal static class SessionAccess
{
    public static bool IsAllowed(ClaimsPrincipal user, Guid callerId, SessionParticipants session, SessionActor actor)
    {
        if (callerId == session.TrainerId)
            return true;

        return actor == SessionActor.ParticipantOrStaff
            && (callerId == session.MemberId || IsStaffOrAdmin(user));
    }

    public static bool IsStaffOrAdmin(ClaimsPrincipal user) =>
        !string.IsNullOrEmpty(user.FindFirstValue("staffRole"))
        || !string.IsNullOrEmpty(user.FindFirstValue("adminRole"));

    public static RouteHandlerBuilder RequireSessionActor(this RouteHandlerBuilder builder, SessionActor actor) =>
        builder.AddEndpointFilter(async (context, next) =>
        {
            var http = context.HttpContext;
            if (!CallerContext.TryGetUserId(http, out var callerId))
                return Results.Unauthorized();

            if (!Guid.TryParse(http.Request.RouteValues["sessionId"]?.ToString(), out var sessionId))
                return await next(context);

            var sender = http.RequestServices.GetRequiredService<ISender>();
            var session = await sender.Send(new GetSessionParticipantsQuery(sessionId), http.RequestAborted);
            if (session.IsFailure)
                return await next(context);

            if (!IsAllowed(http.User, callerId, session.Value, actor))
            {
                return ApiResults.Problem(
                    "FORBIDDEN", "You are not allowed to act on this session.", 403);
            }

            return await next(context);
        });
}
