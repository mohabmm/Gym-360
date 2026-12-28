namespace GymApp.Api.Middleware;

/// <summary>Tells a call that changes something of a gym from one that reads, or that is about the caller's own account and phone.</summary>
internal static class GymChanges
{
    private static readonly PathString[] OwnAccount =
    [
        "/api/v1/identity", "/api/v1/communication/notifications", "/api/v1/communication/notification-preferences",
        "/api/v1/notifications", "/api/v1/observability",
    ];

    /// <summary>What the desk does with other people's accounts, under the identity addresses.</summary>
    private static readonly PathString OtherAccounts = "/api/v1/identity/users";

    public static bool ChangesTheGym(this HttpRequest request) =>
        request.Path.StartsWithSegments("/api") && !OnlyReads(request.Method) && !IsAboutOwnAccount(request.Path);

    private static bool OnlyReads(string method) =>
        HttpMethods.IsGet(method) || HttpMethods.IsHead(method) || HttpMethods.IsOptions(method);

    private static bool IsAboutOwnAccount(PathString path) =>
        OwnAccount.Any(own => path.StartsWithSegments(own)) && !path.StartsWithSegments(OtherAccounts);
}
