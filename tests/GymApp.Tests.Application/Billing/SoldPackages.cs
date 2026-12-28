using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Repositories;
using GymApp.Modules.Billing.Domain.ValueObjects;

namespace GymApp.Tests.Application.Billing;

/// <summary>
/// Makes a substitute package repository remember what was sold and answer "sold since" from it,
/// the way the real table does.
/// </summary>
internal sealed class SoldPackages
{
    private readonly List<SessionPackage> _sold = new();

    public SoldPackages(ISessionPackageRepository packages, IPaymentRepository payments)
    {
        var paid = new List<Payment>();
        payments.AddAsync(Arg.Do<Payment>(paid.Add), Arg.Any<CancellationToken>());
        payments.GetByMemberAsync(default, default, default).ReturnsForAnyArgs(_ => paid.ToList());
        packages.AddAsync(Arg.Do<SessionPackage>(_sold.Add), Arg.Any<CancellationToken>());
        packages.GetSoldSinceAsync(Arg.Any<PackageParticipants>(), Arg.Any<DateTime>(), Arg.Any<CancellationToken>())
            .Returns(call => Since(call.Arg<PackageParticipants>(), call.Arg<DateTime>()));
        packages.GetByMemberAsync(default, default, default).ReturnsForAnyArgs(_ => _sold.ToList());
        packages.HasTrialAsync(Arg.Any<PackageOwner>(), Arg.Any<CancellationToken>())
            .Returns(_ => _sold.Any(p => p.IsTrial));
    }

    public IReadOnlyList<SessionPackage> All => _sold;

    /// <summary>How long ago the remembered sales happened (the rows themselves say "just now").</summary>
    public TimeSpan Age { get; set; } = TimeSpan.Zero;

    private IReadOnlyList<SessionPackage> Since(PackageParticipants soldTo, DateTime sinceUtc) =>
        _sold
            .Where(p => new PackageParticipants(p.GymId, p.MemberId, p.TrainerId) == soldTo)
            .Where(p => p.CreatedAt - Age >= sinceUtc)
            .ToList();
}
