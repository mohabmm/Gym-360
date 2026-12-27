using GymApp.Common.Domain;
using GymApp.Modules.Identity.Domain.Enums;

namespace GymApp.Modules.Identity.Domain.Entities;

public sealed class OtpCode : Entity
{
    /// <summary>After this many wrong guesses the code is dead and a new one has to be sent.</summary>
    public const int MaxWrongTries = 5;

    private OtpCode() { }

    public Guid UserId { get; private set; }
    public string Code { get; private set; } = default!;
    public OtpPurpose Purpose { get; private set; }
    public DateTime ExpiresAt { get; private set; }
    public bool IsUsed { get; private set; }
    public DateTime CreatedAt { get; private set; }
    public int WrongTries { get; private set; }

    public bool IsExpired => DateTime.UtcNow >= ExpiresAt;

    public static OtpCode Create(Guid userId, string code, OtpPurpose purpose, TimeSpan validity)
    {
        return new OtpCode
        {
            Id = Guid.NewGuid(),
            UserId = userId,
            Code = code,
            Purpose = purpose,
            ExpiresAt = DateTime.UtcNow.Add(validity),
            IsUsed = false,
            CreatedAt = DateTime.UtcNow
        };
    }

    public bool IsLocked => WrongTries >= MaxWrongTries;

    /// <summary>Uses the code up when it is the one typed. A wrong guess is counted.</summary>
    public bool TryUse(string typed)
    {
        if (IsUsed || IsLocked)
            return false;

        if (Code != typed)
        {
            WrongTries++;
            return false;
        }

        IsUsed = true;
        return true;
    }
}
