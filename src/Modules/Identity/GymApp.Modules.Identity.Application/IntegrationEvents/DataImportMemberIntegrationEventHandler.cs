using GymApp.Modules.Identity.Application.Common;
using GymApp.Modules.Gyms.IntegrationEvents;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;
using MediatR;
using Microsoft.Extensions.Logging;

namespace GymApp.Modules.Identity.Application.IntegrationEvents;

internal sealed class DataImportMemberIntegrationEventHandler : INotificationHandler<DataImportMemberIntegrationEvent>
{
    private readonly IUserRepository _userRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly ILogger<DataImportMemberIntegrationEventHandler> _logger;

    public DataImportMemberIntegrationEventHandler(
        IUserRepository userRepository,
        IIdentityUnitOfWork unitOfWork,
        ILogger<DataImportMemberIntegrationEventHandler> logger)
    {
        _userRepository = userRepository;
        _unitOfWork = unitOfWork;
        _logger = logger;
    }

    public async Task Handle(DataImportMemberIntegrationEvent n, CancellationToken ct)
    {
        // Old sheets hold local numbers ("010...", or "10..." once Excel drops the 0): read them the
        // way reception's typing is read, so the member is found by phone later.
        var phoneResult = PhoneNumber.Create(MemberPhoneNormalizer.Normalize(n.Phone));
        if (phoneResult.IsFailure)
        {
            _logger.LogWarning("DataImport job {JobId} row {Row}: invalid phone '{Phone}'", n.ImportJobId, n.RowNumber, n.Phone);
            return;
        }

        var existing = await _userRepository.GetByPhoneAsync(phoneResult.Value, ct);
        if (existing is not null)
            BackfillExistingMember(existing, n);
        else
            await _userRepository.AddAsync(CreateImportedTrainee(n, phoneResult.Value, await ResolveEmailAsync(n, ct)), ct);

        await _unitOfWork.SaveChangesAsync(ct);
    }

    private void BackfillExistingMember(User existing, DataImportMemberIntegrationEvent n)
    {
        // Backfill NationalId for an already-known member so a migration import
        // still lands the identity number even when the person pre-exists.
        existing.SetNationalId(n.NationalId);

        if (!existing.GymMemberships.Any(m => m.IsActiveAt(n.GymId)))
        {
            var link = existing.LinkToGym(new() { GymId = n.GymId, Role = UserRole.Trainee, Section = n.Section, MemberNumber = n.MemberNumber });
            if (link.IsFailure)
                _logger.LogWarning("DataImport job {JobId} row {Row}: not linked to the gym: {Error}", n.ImportJobId, n.RowNumber, link.Error);
        }

        _userRepository.Update(existing);
    }

    private static User CreateImportedTrainee(DataImportMemberIntegrationEvent n, PhoneNumber phone, Email email)
    {
        var user = User.Create(
            new NewUserDetails
            {
                Email = email,
                PhoneNumber = phone,
                PasswordHash = string.Empty,
                FirstName = n.FirstName,
                LastName = n.LastName,
                // An account must say one of the two; the import check has told the gym about a word we don't know.
                Gender = WrittenGender.Read(n.Gender) ?? Gender.Male,
                DateOfBirth = n.DateOfBirth,
                NationalId = n.NationalId
            },
            UserRole.Trainee);

        user.LinkToGym(new() { GymId = n.GymId, Role = UserRole.Trainee, Section = n.Section, MemberNumber = n.MemberNumber });
        return user;
    }

    // Falls back to a synthetic, gym-scoped address when the row has no (valid) email, or one that
    // another account signs in with: a family often gives the gym one address, and the second member
    // with it was left out of the import.
    private async Task<Email> ResolveEmailAsync(DataImportMemberIntegrationEvent n, CancellationToken ct)
    {
        var email = TryCreateEmail(n.Email);
        return email is not null && !await _userRepository.ExistsAsync(email, ct)
            ? email
            : Email.Create($"imported-{n.MemberNumber}-{n.GymId:N}@gymapp.local").Value;
    }

    private static Email? TryCreateEmail(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
            return null;

        var emailResult = Email.Create(raw);
        return emailResult.IsSuccess ? emailResult.Value : null;
    }
}
