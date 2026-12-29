using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Identity.Application.Abstractions;
using GymApp.Modules.Identity.Application.Contracts;
using GymApp.Modules.Identity.Domain.Entities;
using GymApp.Modules.Identity.Domain.Enums;
using GymApp.Modules.Identity.Domain.Repositories;
using GymApp.Modules.Identity.Domain.ValueObjects;

namespace GymApp.Modules.Identity.Application.Commands.ForgotPassword;

internal sealed class ForgotPasswordCommandHandler : ICommandHandler<ForgotPasswordCommand>
{
    private readonly IUserRepository _userRepository;
    private readonly IOtpCodeRepository _otpCodeRepository;
    private readonly IIdentityUnitOfWork _unitOfWork;
    private readonly IOtpSender _otpSender;

    private const int MaxCodesPerHour = 5;
    private static readonly TimeSpan BetweenMails = TimeSpan.FromMinutes(1);
    private static readonly TimeSpan OtpValidity = TimeSpan.FromMinutes(15);

    public ForgotPasswordCommandHandler(
        IUserRepository userRepository,
        IOtpCodeRepository otpCodeRepository,
        IIdentityUnitOfWork unitOfWork,
        IOtpSender otpSender)
    {
        _userRepository = userRepository;
        _otpCodeRepository = otpCodeRepository;
        _unitOfWork = unitOfWork;
        _otpSender = otpSender;
    }

    public async Task<Result> Handle(ForgotPasswordCommand request, CancellationToken cancellationToken)
    {
        var emailResult = Email.Create(request.Email);
        if (emailResult.IsFailure)
            return Result.Success(); // Don't reveal if email exists

        var user = await _userRepository.GetByEmailAsync(emailResult.Value, cancellationToken);
        if (user is null)
            return Result.Success(); // Don't reveal if email exists

        // Nobody signs in to ask for this, so it is limited: every new code gives five more guesses
        // at the account, and lands in the person's inbox. The answer stays the same.
        var sentLastHour = await _otpCodeRepository.GetCountInWindowAsync(
            user.Id, OtpPurpose.PasswordReset, TimeSpan.FromHours(1), cancellationToken);
        if (sentLastHour >= MaxCodesPerHour || await WasJustSentAsync(user.Id, cancellationToken))
            return Result.Success();

        var code = Random.Shared.Next(100000, 999999).ToString();
        var otpCode = OtpCode.Create(user.Id, code, OtpPurpose.PasswordReset, OtpValidity);

        await _otpCodeRepository.AddAsync(otpCode, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);

        await _otpSender.SendAsync(
            new OtpMessage(user.Email.Value, code, OtpPurpose.PasswordReset, OtpValidity), cancellationToken);

        return Result.Success();
    }

    // Pressed again and again: the mail of a moment ago is on its way, and its code still works.
    private async Task<bool> WasJustSentAsync(Guid userId, CancellationToken cancellationToken)
    {
        var last = await _otpCodeRepository.GetLatestAsync(userId, OtpPurpose.PasswordReset, cancellationToken);
        return last is { IsUsed: false, WrongTries: < OtpCode.MaxWrongTries } && last.CreatedAt > DateTime.UtcNow - BetweenMails;
    }
}
