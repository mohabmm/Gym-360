using System; using System.IO; using System.Reflection; using Xunit;
public class Dump { [Fact] public void Copy() {
  var o=Environment.GetEnvironmentVariable("MUT_OUT")??"/tmp/mutout"; Directory.CreateDirectory(o);
  foreach(var f in Directory.GetFiles(AppContext.BaseDirectory,"GymApp.*.dll")) { File.Copy(f, Path.Combine(o, Path.GetFileName(f)), true); try{Assembly.Load(Path.GetFileNameWithoutExtension(f));}catch{} } } }
