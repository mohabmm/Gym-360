using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Modules.Billing.Domain.Entities;

public sealed class SessionPackageTemplate : Entity
{
    private SessionPackageTemplate() { }

    public Guid GymId { get; private set; }
    public string Name { get; private set; } = default!;
    public int SessionCount { get; private set; }
    public Money PricePerSession { get; private set; } = default!;
    public Money TotalPrice { get; private set; } = default!;
    /// <summary>Days a bought package stays valid; null when the gym sets no limit.</summary>
    public int? ValidityDays { get; private set; }
    public bool IsActive { get; private set; }
    public DateTime CreatedAt { get; private set; }

    public static SessionPackageTemplate Create(SessionPackageTemplateDetails details)
    {
        return new SessionPackageTemplate
        {
            Id = Guid.NewGuid(),
            GymId = details.GymId,
            Name = details.Name,
            SessionCount = details.SessionCount,
            PricePerSession = details.PricePerSession,
            TotalPrice = details.TotalPrice,
            ValidityDays = details.ValidityDays,
            IsActive = true,
            CreatedAt = DateTime.UtcNow
        };
    }

    public void Update(PackageTerms terms)
    {
        Name = terms.Name;
        SessionCount = terms.SessionCount;
        PricePerSession = terms.PricePerSession;
        TotalPrice = terms.TotalPrice;
        ValidityDays = terms.ValidityDays;
    }

    public void Activate() => IsActive = true;

    public void Deactivate() => IsActive = false;
}
