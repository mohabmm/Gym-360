using System.Collections.Concurrent; using System.Diagnostics; using System.Reflection; using System.Text.Json; using Xunit; using Xunit.Sdk;
namespace MutRun;
// record <out>                         every test alone: seconds + mutants it reaches
// run <plan.json> <results.jsonl>      plan: [{m:"Asm:id", t:[tests]}]; switches mutants inside one process
// fresh <Asm:id> <tests.txt> <results> one mutant active from the very start
public static class Entry {
  static readonly string[] Suites = { "Domain", "Application", "Architecture", "Integration", "Functional" };
  public record T(string Id, Type Type, MethodInfo M, List<object?[]> Rows);
  static Dictionary<string, T> tests = new(); static List<Ctl> ctl = new(); static readonly Dictionary<Type, object> fixtures = new();
  public class Ctl { public string Asm = ""; public FieldInfo Active = null!, Capture = null!; public MethodInfo Get = null!, Reset = null!; }
  static void Load() {
    foreach (var f in Directory.GetFiles(AppContext.BaseDirectory, "GymApp.*.dll")) { var n = Path.GetFileNameWithoutExtension(f); if (n.StartsWith("GymApp.Tests")) continue; Assembly a; try { a = Assembly.Load(n); } catch { continue; }
      Type[] ts; try { ts = a.GetTypes(); } catch (ReflectionTypeLoadException e) { ts = e.Types.Where(x => x != null).ToArray()!; }
      var c = ts.FirstOrDefault(t => t.Name == "MutantControl"); if (c == null) continue; const BindingFlags B = BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic;
      ctl.Add(new Ctl { Asm = n, Active = c.GetField("ActiveMutant", B)!, Capture = c.GetField("CaptureCoverage", B)!, Get = c.GetMethod("GetCoverageData", B)!, Reset = c.GetMethod("ResetCoverage", B)! }); }
    foreach (var s in Suites) { var a = Assembly.Load("GymApp.Tests." + s);
      foreach (var t in a.GetTypes().Where(t => t.IsClass && !t.IsAbstract)) foreach (var m in t.GetMethods(BindingFlags.Instance | BindingFlags.Static | BindingFlags.Public)) {
        var fa = m.GetCustomAttribute<FactAttribute>(); if (fa == null || fa.Skip != null) continue; var rows = new List<object?[]>();
        if (fa is TheoryAttribute) { foreach (var d in m.GetCustomAttributes<DataAttribute>()) rows.AddRange(d.GetData(m).Select(r => r ?? new object?[] { null })); } else rows.Add(Array.Empty<object?>());
        var id = (t.GetConstructors()[0].GetParameters().Any(p => p.ParameterType.Name.StartsWith("Hard")) ? "Hard" : s) + "|" + t.FullName + "." + m.Name; while (tests.ContainsKey(id)) id += "'"; tests[id] = new T(id, t, m, rows); } }
  }
  static async Task<object> Fixture(Type t) { if (fixtures.TryGetValue(t, out var f)) return f; f = Activator.CreateInstance(t)!; if (f is IAsyncLifetime l) await l.InitializeAsync(); fixtures[t] = f; return f; }
  static object? Fit(object? v, Type t) { if (v == null) return null; var u = Nullable.GetUnderlyingType(t) ?? t; if (u.IsInstanceOfType(v)) return v; if (u.IsEnum) return Enum.ToObject(u, v); try { return v is IConvertible ? Convert.ChangeType(v, u, System.Globalization.CultureInfo.InvariantCulture) : v; } catch { return v; } }
  static object?[] Args(MethodInfo m, object?[] row) { var ps = m.GetParameters(); if (ps.Length > 0 && ps[^1].IsDefined(typeof(ParamArrayAttribute)) && !(row.Length == ps.Length && (row[^1] == null || ps[^1].ParameterType.IsInstanceOfType(row[^1])))) { var et = ps[^1].ParameterType.GetElementType()!; var rest = row.Skip(ps.Length - 1).ToArray(); var arr = Array.CreateInstance(et, rest.Length); for (int i = 0; i < rest.Length; i++) arr.SetValue(Fit(rest[i], et), i); row = row.Take(ps.Length - 1).Append(arr).ToArray(); }
    return ps.Select((p, i) => i < row.Length ? Fit(row[i], p.ParameterType) : p.HasDefaultValue ? p.DefaultValue : null).ToArray(); }
  static async Task Once(T t, object?[] row) {
    var c = t.Type.GetConstructors()[0]; var ps = new List<object?>(); foreach (var p in c.GetParameters()) ps.Add(await Fixture(p.ParameterType));
    object o; try { o = c.Invoke(ps.ToArray()); } catch (TargetInvocationException e) { throw e.InnerException!; }
    try { if (o is IAsyncLifetime l) await l.InitializeAsync(); object? r; try { r = t.M.Invoke(o, Args(t.M, row)); } catch (TargetInvocationException e) { throw e.InnerException!; } if (r is Task k) await k; else if (r is ValueTask v) await v; }
    finally { if (o is IAsyncLifetime l2) await l2.DisposeAsync(); (o as IDisposable)?.Dispose(); } }
  // null = passed; "timeout" = never came back
  static async Task<string?> Exec(T t, double limit) {
    var work = Task.Run(async () => { foreach (var row in t.Rows) await Once(t, row); });
    if (await Task.WhenAny(work, Task.Delay(TimeSpan.FromSeconds(limit))) != work) return "timeout";
    try { await work; return null; } catch (Exception e) { if (Environment.GetEnvironmentVariable("MUT_V") != null) Console.Error.WriteLine(e); return e.GetType().Name + ": " + (e.Message.Length > 160 ? e.Message[..160] : e.Message).Replace('\n', ' '); } }
  static void Set(string? m) { int id = -1; Ctl? on = null; if (m != null) { var p = m.Split(':'); id = int.Parse(p[1]); on = ctl.First(c => c.Asm == p[0]); } foreach (var c in ctl) c.Active.SetValue(null, c == on ? id : -1); }
  static void Cap(bool b) { foreach (var c in ctl) { c.Reset?.Invoke(null, null); c.Capture.SetValue(null, b); } }
  static (List<string> n, List<string> s) Take() { var n = new List<string>(); var s = new List<string>(); foreach (var c in ctl) { var d = (System.Collections.IEnumerable)c.Get.Invoke(null, null)!; int i = 0; foreach (var l in d) { if (l != null) foreach (var x in (System.Collections.IEnumerable)l) (i == 0 ? n : s).Add(c.Asm + ":" + x); i++; } } return (n, s); }
  static async Task Hosts() { foreach (var t in tests.Values.SelectMany(t => t.Type.GetConstructors()[0].GetParameters()).Select(p => p.ParameterType).Distinct().ToList()) await Fixture(t); }
  static double Limit(double baseSec) => Math.Max(20, baseSec * 6 + 15);
  static async Task<int> Main(string[] a) {
    Console.SetOut(TextWriter.Null); var err = Console.Error; Load(); err.WriteLine($"tests {tests.Count} mutated assemblies {ctl.Count}");
    if (a[0] == "record") { Set(null); Cap(true); var only = a.Length > 2 ? a[2].Split(',') : null; var fx = tests.Values.Where(t => only == null || only.Any(o => t.Id.StartsWith(o))).SelectMany(t => t.Type.GetConstructors()[0].GetParameters()).Select(p => p.ParameterType).Distinct().ToList(); foreach (var f in fx) await Fixture(f); await Task.Delay(8000); var start = Take(); var res = new Dictionary<string, object>(); int bad = 0;
      int k=0; var all=Stopwatch.StartNew(); foreach (var t in tests.Values.Where(t => only == null || only.Any(o => t.Id.StartsWith(o)))) { if (++k % 25 == 0) err.WriteLine($"{k} {all.Elapsed.TotalSeconds:F0}s {t.Id}"); Take(); var w = Stopwatch.StartNew(); var r = await Exec(t, 180); var c = Take(); if (r != null) { bad++; err.WriteLine("FAIL " + t.Id + " " + r); } res[t.Id] = new { sec = w.Elapsed.TotalSeconds, n = c.n, s = c.s, fail = r }; }
      await Task.Delay(5000); var idle = Take(); File.WriteAllText(a[1], JsonSerializer.Serialize(new { startup = start.n.Concat(start.s).Distinct(), idle = idle.n, tests = res })); err.WriteLine($"recorded {res.Count} failed {bad}"); Environment.Exit(0); }
    if (a[0] == "run") { var budget = double.Parse(Environment.GetEnvironmentVariable("MUT_LIFE") ?? "600"); var plan = JsonSerializer.Deserialize<List<Item>>(File.ReadAllText(a[1]))!; var done = File.Exists(a[2]) ? File.ReadAllLines(a[2]).Select(l => l.Split('\t')[0]).ToHashSet() : new(); using var o = new StreamWriter(a[2], true) { AutoFlush = true };
      Set(null); var life = Stopwatch.StartNew();
      foreach (var it in plan.Where(p => !done.Contains(p.m))) { if (life.Elapsed.TotalSeconds > budget) Environment.Exit(75);
        File.WriteAllText(a[2]+".now", it.m); var spent = Stopwatch.StartNew(); string st = "survived", by = "", why = ""; int ran = 0;
        foreach (var x in it.t) { if (!tests.TryGetValue(x.id, out var t)) continue; if (spent.Elapsed.TotalSeconds > 300) { st = "survived-cut"; break; }
          foreach (var p in t.Type.GetConstructors()[0].GetParameters()) await Fixture(p.ParameterType);
          Set(it.m); var r = await Exec(t, Limit(x.s)); Set(null); ran++; if (r == null) continue;
          if (r == "timeout") { o.WriteLine($"{it.m}\ttimeout\t{x.id}\t\t{ran}"); Environment.Exit(76); }
          var again = await Exec(t, Limit(x.s)); if (again != null) { // without the mutant it fails too: the mutant left damage behind, or the test is not steady
            o.WriteLine($"{it.m}\tkilled?\t{x.id}\t{r}\t{ran}"); Environment.Exit(77); }
          st = "killed"; by = x.id; why = r; break; }
        o.WriteLine($"{it.m}\t{st}\t{by}\t{why.Replace('\t', ' ')}\t{ran}\t{spent.Elapsed.TotalSeconds:F1}"); }
      Environment.Exit(0); }
    if (a[0] == "fresh") { var ids = File.ReadAllLines(a[2]); using var o = new StreamWriter(a[3], true) { AutoFlush = true }; Set(a[1]); string st = "survived", by = "", why = ""; int ran = 0;
      foreach (var id in ids) { if (!tests.TryGetValue(id, out var t)) continue; try { foreach (var p in t.Type.GetConstructors()[0].GetParameters()) { var f = Fixture(p.ParameterType); if (await Task.WhenAny(f, Task.Delay(180000)) != f) throw new TimeoutException("the server did not start"); await f; } } catch (Exception e) { st = "killed"; by = "startup"; why = e.GetType().Name + " " + e.Message.Split('\n')[0]; break; }
        var r = await Exec(t, 90); ran++; if (r != null) { st = "killed"; by = id; why = r; break; } }
      o.WriteLine($"{a[1]}\t{st}\t{by}\t{why.Replace('\t', ' ')}\t{ran}"); Environment.Exit(0); }
    return 1; }
  public record Item(string m, List<X> t); public record X(string id, double s);
}
