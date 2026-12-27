using GymApp.Modules.Gyms.Domain.Entities;

namespace GymApp.Modules.Gyms.Domain.Repositories;

public interface ICheckInRepository
{
    Task<CheckIn?> GetLatestForMemberAsync(Guid gymId, Guid memberId, CancellationToken cancellationToken = default);
    /// <summary>All the person's visits, newest first: for the copy of their own data.</summary>
    Task<List<CheckIn>> ListForMemberAsync(Guid memberId, CancellationToken cancellationToken = default);
    Task AddAsync(CheckIn checkIn, CancellationToken cancellationToken = default);
}
