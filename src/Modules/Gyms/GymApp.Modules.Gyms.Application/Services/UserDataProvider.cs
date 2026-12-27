using GymApp.Common.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Repositories;

namespace GymApp.Modules.Gyms.Application.Services;

/// <summary>
/// The gym's part of "Download my data": the member's visits and the intake form with their medical
/// answers. The gym link itself comes from Identity; notes the gym wrote for its own staff stay out,
/// as they do everywhere else for members.
/// </summary>
internal sealed class UserDataProvider : IUserDataProvider
{
    private readonly ICheckInRepository _checkInRepository;
    private readonly IMemberOnboardingRepository _onboardingRepository;

    public UserDataProvider(ICheckInRepository checkInRepository, IMemberOnboardingRepository onboardingRepository)
    {
        _checkInRepository = checkInRepository;
        _onboardingRepository = onboardingRepository;
    }

    public string ModuleName => "Gyms";

    public async Task<object> GetUserDataAsync(Guid userId, CancellationToken cancellationToken = default)
    {
        var checkIns = await _checkInRepository.ListForMemberAsync(userId, cancellationToken);
        var forms = await _onboardingRepository.ListForMemberAsync(userId, cancellationToken);

        return new
        {
            CheckIns = checkIns.Select(c => new { c.GymId, c.CheckedInAt, Method = c.Method.ToString() }),
            IntakeForms = forms.Select(f => new
            {
                f.GymId,
                f.MedicalHistory,
                f.FitnessGoals,
                f.Injuries,
                f.Medications,
                f.FitnessLevel
            })
        };
    }
}
