using GymApp.Modules.Billing.Application.IntegrationEvents;
using GymApp.Modules.Billing.Domain.Entities;

namespace GymApp.Modules.Billing.Application.Services;

/// <summary>
/// The one rule for "the trainee bought this package": it is not a free trial, and it was either
/// paid for (price above 0) or carried over from the gym's old records by the import.
/// Free sessions the desk gives away (price 0) are not a purchase: they do not convert a trial,
/// take the trainee off the "finished trial, did not buy" list, close a lead or stop the
/// post-trial reminders.
/// </summary>
internal static class PackagePurchase
{
    public static bool IsPurchase(SessionPackage package) => IsPurchase(package.IsTrial, KindOf(package));

    public static bool IsPurchase(PtPackageFact package) => IsPurchase(package.IsTrial, package.Kind);

    /// <summary>When each of the packages the trainee bought was created.</summary>
    public static List<DateTime> PurchaseDates(IEnumerable<SessionPackage> packages) =>
        packages.Where(IsPurchase).Select(p => p.CreatedAt).ToList();

    public static PtPackageKind KindOf(SessionPackage package)
    {
        if (package.WasNeverUsed)
            return PtPackageKind.Undone;

        if (package.TemplateId == DataImportSessionPackageIntegrationEventHandler.ImportedPackageTemplateId)
            return PtPackageKind.Imported;

        return (package.TotalPrice?.Amount ?? 0m) > 0m ? PtPackageKind.Sold : PtPackageKind.Free;
    }

    private static bool IsPurchase(bool isTrial, PtPackageKind kind) =>
        !isTrial && kind is (PtPackageKind.Sold or PtPackageKind.Imported);
}
