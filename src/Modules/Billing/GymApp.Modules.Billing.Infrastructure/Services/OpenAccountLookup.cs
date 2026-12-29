using GymApp.Modules.Billing.Application.Services;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Shared;

namespace GymApp.Modules.Billing.Infrastructure.Services;

internal sealed class OpenAccountLookup : IOpenAccountLookup
{
    private readonly ISessionPackageRepository _packages;
    private readonly PackageMoneyLookup _money;

    public OpenAccountLookup(ISessionPackageRepository packages, PackageMoneyLookup money)
    {
        _packages = packages;
        _money = money;
    }

    public async Task<bool> HasSomethingOpenAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default)
    {
        var packages = await _packages.GetByMemberAsync(gymId, memberId, cancellationToken);
        if (packages.Any(p => p.Status == PackageStatus.Active))
            return true;

        return (await _money.OfAsync(packages, cancellationToken)).Values.Any(m => m.IsOwed);
    }
}
