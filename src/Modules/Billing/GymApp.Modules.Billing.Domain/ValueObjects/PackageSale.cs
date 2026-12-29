using GymApp.Common.Domain;
using GymApp.Modules.Billing.Domain.Entities;

namespace GymApp.Modules.Billing.Domain.ValueObjects;

/// <summary>
/// What makes two sales the same sale: the package picked from the gym's list, or the same number of
/// sessions for the same money. A package from the list is another kind of sale, whatever its size and price.
/// </summary>
public sealed record SaleTerms
{
    private SaleTerms() { }

    public Guid TemplateId { get; private init; }
    public int Sessions { get; private init; }
    public decimal Price { get; private init; }
    public bool IsTrial { get; private init; }

    public static SaleTerms FromTheList(Guid templateId) => new() { TemplateId = templateId };

    public static SaleTerms OfAnySize(int sessions, decimal price, bool isTrial = false) =>
        new() { Sessions = sessions, Price = decimal.Round(price, 2), IsTrial = isTrial };

    /// <summary>
    /// What it was sold for, also after the desk put the price right: counted at the new price it was as if
    /// never sold, and the same offer could not be sold to that member again.
    /// </summary>
    public static SaleTerms Of(SessionPackage sold) => sold.TemplateId == Guid.Empty
        ? OfAnySize(sold.TotalSessions, sold.PriceBefore ?? sold.TotalPrice.Amount, sold.IsTrial)
        : FromTheList(sold.TemplateId);
}

/// <summary>A sale the desk asks for: to whom, with which coach, and what.</summary>
public sealed record PackageSale(PackageParticipants SoldTo, SaleTerms Terms)
{
    public bool IsSameAs(SessionPackage sold) =>
        SoldTo == new PackageParticipants(sold.GymId, sold.MemberId, sold.SoldWith) && Terms == SaleTerms.Of(sold);

    /// <summary>
    /// The package's id, so that copies of one sale sent at the same moment are one package.
    /// </summary>
    /// <param name="timesSoldBefore">The member may buy the same again next month: that is another package.</param>
    public Guid PackageId(int timesSoldBefore) => StableId.From(
        $"package|{SoldTo.GymId:N}|{SoldTo.MemberId:N}|{SoldTo.TrainerId:N}|{Terms.TemplateId:N}|{Terms.Sessions}|{Terms.Price:F2}|{Terms.IsTrial}|{timesSoldBefore}");
}
