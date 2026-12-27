using System.Text.RegularExpressions;

namespace GymApp.Tests.Integration.Wiring;

/// <summary>One place in an app or site that calls the server. <c>Method</c> is empty when the line does not say it.</summary>
internal sealed record ClientCall(string Method, string Path, string Where)
{
    public override string ToString() => $"{(Method.Length == 0 ? "?" : Method)} {Path} ({Where})";
}

/// <summary>
/// Reads the source of the phone apps, the shared phone package, both websites and their shared package
/// for every address they call. Read each time, so a new button cannot be forgotten in a list.
/// A part that changes (an id) is written {}.
/// </summary>
internal static class ClientAddresses
{
    private const string Interpolated = @"\$\{(?:[^{}]|\{[^{}]*\})*\}";

    private static readonly string Root = FindRoot();

    private static readonly Dictionary<string, string> Methods = new(StringComparer.OrdinalIgnoreCase)
    {
        ["get"] = "GET", ["getPaginated"] = "GET", ["getBytes"] = "GET", ["download"] = "GET", ["useApiQuery"] = "GET",
        ["post"] = "POST", ["postVoid"] = "POST", ["upload"] = "POST", ["postData"] = "POST",
        ["put"] = "PUT", ["putVoid"] = "PUT", ["putData"] = "PUT",
        ["patch"] = "PATCH", ["delete"] = "DELETE",
    };

    public static IReadOnlyList<ClientCall> OfThePhones() => Calls(
        Sources(new CodeFolder("gymapp-mobile", "*.dart", "/lib/", "api_endpoints.dart")),
        new Client(PhoneConstants(), new Regex(@"ApiEndpoints\.(?<name>\w+)|'(?<text>[^'\n]*ApiEndpoints\.[^'\n]*)'|'(?<text>/api/v1/[^'\n]*)'"), "ApiEndpoints."));

    public static IReadOnlyList<ClientCall> OfTheWebsites() => Calls(
        Sources(new CodeFolder("gym-360-web", "*.ts*", "/", "api-endpoints.ts")).Where(source => !source.File.Contains("/e2e/") && !source.File.Contains("/flows/")),
        new Client(WebConstants(), new Regex(
            @"\b(?<name>(?:IDENTITY|GYMS|TRAINING|SCHEDULING|BILLING|COMMUNICATION|GAMIFICATION|PROGRESS|NUTRITION|ADMIN|FEATURE_FLAGS)(?:_ENDPOINTS)?\.\w+)" +
            @"|['`](?:\$\{(?:API_URL|apiBase)\})?(?<text>/(?:identity|gyms|training|scheduling|billing|communication|gamification|progress|nutrition|admin|feature-flags)/[^'`\n]*)['`]"), ""))
        .Where(call => call.Method.Length > 0 || !IsPageOfTheSite(call)).ToList();

    // "/gyms/onboarding" is also a page of the admin site: outside a call it is where a link leads.
    private static bool IsPageOfTheSite(ClientCall call) => call.Path is "/api/v1/gyms/onboarding";

    private sealed record Source(string File, string Text);

    /// <summary>The code files of one app: those whose path has <c>MustContain</c> in it, without the list of addresses itself.</summary>
    private sealed record CodeFolder(string Folder, string Pattern, string MustContain, string ConstantsFile);

    /// <summary>The names an app gives to addresses, and how its code mentions one.</summary>
    private sealed record Client(Dictionary<string, string> Constants, Regex Mention, string Prefix)
    {
        /// <summary>Puts the named addresses in and {} for everything else that changes; leaves the question part out.</summary>
        public string Fill(string text) => Regex.Replace(text, Interpolated + @"|\$\w+", part =>
        {
            var name = Regex.Match(part.Value, $@"{Regex.Escape(Prefix)}(?<name>\w+)").Groups["name"].Value;
            return Constants.GetValueOrDefault(name, "{}");
        }).Split('?')[0];
    }

    private static List<ClientCall> Calls(IEnumerable<Source> sources, Client client) =>
        (from source in sources
         from mention in client.Mention.Matches(source.Text)
         where !IsInsideText(source, mention)
         select new ClientCall(MethodBefore(source, mention), PathOf(mention, client), source.File)).ToList();

    // 'ApiEndpoints.x' inside a longer text is found again as a name; the text is the whole address.
    private static bool IsInsideText(Source source, Match mention) =>
        mention.Groups["name"].Success && source.Text[Math.Max(0, mention.Index - 2)..mention.Index] == "${";

    /// <summary>The call this address is the first thing in: "client.get&lt;Gym&gt;(" or "apiPut(".</summary>
    private static string MethodBefore(Source source, Match mention)
    {
        var before = source.Text[..mention.Index];
        var call = Regex.Match(before[Math.Max(0, before.LastIndexOf(';'))..],
            $@"\b(?<verb>(?:api)?(?:{string.Join('|', Methods.Keys)}))(?:<[^()]*?(?:\([^()]*\)[^()]*?)*?>)?\(\s*(?:path:\s*|\[[^\]]*\],\s*)?$",
            RegexOptions.RightToLeft | RegexOptions.IgnoreCase);
        return call.Success ? Methods[Regex.Replace(call.Groups["verb"].Value, "^api", "")] : "";
    }

    private static string PathOf(Match mention, Client client)
    {
        var name = mention.Groups["name"];
        var address = name.Success ? client.Constants[name.Value.Replace("_ENDPOINTS", "")] : client.Fill(mention.Groups["text"].Value);
        return address.StartsWith("/api/") ? address : $"/api/v1{address}";
    }

    private static Dictionary<string, string> PhoneConstants()
    {
        var file = File.ReadAllText(Path.Combine(Root, "gymapp-mobile/packages/gymapp_core/lib/src/constants/api_endpoints.dart"));
        var constants = new Dictionary<string, string>();
        foreach (Match line in Regex.Matches(file, @"static (?:const )?String (?<name>\w+)\s*(?:\([^)]*\))?\s*(?:=>|=)\s*(?<text>(?:'[^']*'\s*)+);"))
        {
            var text = string.Concat(Regex.Matches(line.Groups["text"].Value, "'([^']*)'").Select(piece => piece.Groups[1].Value));
            constants[line.Groups["name"].Value] = new Client(constants, null!, "").Fill(text);
        }
        return constants;
    }

    private static Dictionary<string, string> WebConstants()
    {
        var file = File.ReadAllText(Path.Combine(Root, "gym-360-web/packages/@gym360/ui/src/lib/api-endpoints.ts"));
        var none = new Client([], null!, "");
        return (from section in Regex.Matches(file, @"export const (?<group>\w+) = \{(?<body>.*?)\n\} as const", RegexOptions.Singleline)
                from line in Regex.Matches(section.Groups["body"].Value, @"^  (?<name>\w+):[^'`]*['`](?<text>[^'`]*)['`]", RegexOptions.Multiline)
                select (Name: $"{section.Groups["group"].Value}.{line.Groups["name"].Value}", Path: none.Fill(line.Groups["text"].Value)))
            .ToDictionary(constant => constant.Name, constant => constant.Path);
    }

    private static IEnumerable<Source> Sources(CodeFolder code) =>
        from path in Directory.EnumerateFiles(Path.Combine(Root, code.Folder), code.Pattern, SearchOption.AllDirectories)
        let file = Path.GetRelativePath(Root, path).Replace('\\', '/')
        where file.Contains(code.MustContain) && !file.EndsWith(code.ConstantsFile)
              && !Regex.IsMatch(file, @"node_modules|/\.|/build/|/dist/|\.test\.|__tests__|test-support|\.g\.dart|\.freezed\.")
        select new Source(file, Regex.Replace(File.ReadAllText(path), @"^\s*(//|\*).*$", "", RegexOptions.Multiline));

    private static string FindRoot()
    {
        var folder = new DirectoryInfo(AppContext.BaseDirectory);
        while (!File.Exists(Path.Combine(folder.FullName, "GymApp.sln")))
            folder = folder.Parent!;
        return folder.FullName;
    }
}
