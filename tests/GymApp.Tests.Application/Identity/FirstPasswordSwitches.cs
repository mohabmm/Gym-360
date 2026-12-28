using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Services;
using GymApp.Modules.Identity.Domain.Entities;

namespace GymApp.Tests.Application.Identity;

/// <summary>The super admin's two switches about first passwords, as saved. None saved: the defaults.</summary>
internal static class FirstPasswordSwitches
{
    public static FirstPasswordPolicy Policy(params (string Key, string Value)[] saved)
    {
        var settings = Substitute.For<IPlatformSettingsRepository>();
        settings.GetAllAsync(Arg.Any<CancellationToken>())
            .Returns(saved.Select(s => PlatformSetting.Create(s.Key, s.Value, null)).ToList());
        return new FirstPasswordPolicy(settings);
    }

    public static FirstPasswordPolicy OwnForEach => Policy((Modules.Identity.Application.Common.FirstPasswordSettings.OwnForEachKey, "true"));
}
