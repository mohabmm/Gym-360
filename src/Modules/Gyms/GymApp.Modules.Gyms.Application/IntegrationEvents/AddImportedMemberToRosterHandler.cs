using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Application.Contracts;
using GymApp.Modules.Gyms.Domain.Errors;
using GymApp.Modules.Gyms.Domain.Repositories;
using GymApp.Modules.Gyms.Domain.ValueObjects;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Shared;
using MediatR;
using Microsoft.Extensions.Logging;

namespace GymApp.Modules.Gyms.Application.IntegrationEvents;

/// <summary>
/// Puts an imported member on the gym's own roster, with the number, section and join date of the
/// sheet. Identity's handler of the same event creates the account; without this one the person had
/// an account but the gym's member list, check-in and member apps did not know them.
/// </summary>
internal sealed class AddImportedMemberToRosterHandler : INotificationHandler<DataImportMemberIntegrationEvent>
{
    private readonly IGymRepository _gymRepository;
    private readonly IGymMemberDirectory _memberDirectory;
    private readonly IGymMemberLookup _memberLookup;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly ILogger<AddImportedMemberToRosterHandler> _logger;

    public AddImportedMemberToRosterHandler(
        IGymRepository gymRepository,
        IGymMemberDirectory memberDirectory,
        IGymMemberLookup memberLookup,
        IGymsUnitOfWork unitOfWork,
        ILogger<AddImportedMemberToRosterHandler> logger)
    {
        _gymRepository = gymRepository;
        _memberDirectory = memberDirectory;
        _memberLookup = memberLookup;
        _unitOfWork = unitOfWork;
        _logger = logger;
    }

    public async Task Handle(DataImportMemberIntegrationEvent n, CancellationToken ct)
    {
        // Throwing hands the row back to the outbox, which tries again once the account exists.
        var memberId = await _memberLookup.GetUserIdByMemberNumberAsync(n.GymId, n.MemberNumber, ct)
            ?? throw new InvalidOperationException(
                $"DataImport job {n.ImportJobId} row {n.RowNumber}: member '{n.MemberNumber}' has no account yet.");

        var gym = await _gymRepository.GetByIdAsync(n.GymId, ct);
        if (gym is null)
            return;

        var added = gym.AddMember(new MemberId(memberId));
        if (added.IsFailure && added.Error != GymErrors.MemberAlreadyAdded)
        {
            _logger.LogWarning("DataImport job {JobId} row {Row}: not added to the roster: {Error}",
                n.ImportJobId, n.RowNumber, added.Error);
            return;
        }

        _gymRepository.Update(gym);
        await _memberDirectory.RegisterAsync(
            new GymMemberRegistration(n.GymId, memberId)
            {
                PreferredNumber = n.MemberNumber,
                Section = n.Section,
                JoinedAt = n.JoinedAt,
                IsJoiningNow = added.IsSuccess,
            }, ct);
        await _unitOfWork.SaveChangesAsync(ct);
    }
}
