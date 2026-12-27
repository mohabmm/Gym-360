namespace GymApp.Modules.Billing.Application.Abstractions;

/// <summary>Gives every gym the current plans and features after the platform admin changed them.</summary>
public interface IPlanCatalogPublisher
{
    Task PublishAsync(CancellationToken cancellationToken = default);
}
