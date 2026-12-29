using FluentValidation;
using GymApp.Common.Application.Text;

namespace GymApp.Modules.Gyms.Application.Commands.UpdateGym;

internal sealed class UpdateGymCommandValidator : AbstractValidator<UpdateGymCommand>
{
    public UpdateGymCommandValidator()
    {
        RuleFor(x => x.GymId).NotEmpty();
        // Not sent: it stays as it is.
        RuleFor(x => x.Name).NotEmpty().WithMessage("The gym needs a name.").MaximumLength(200).When(x => x.Name is not null);
        RuleFor(x => x.Description).MaximumLength(1000).When(x => x.Description is not null);
        RuleFor(x => x.Address!.Street).NotEmpty().MaximumLength(200).When(x => x.Address is not null);
        RuleFor(x => x.Address!.City).NotEmpty().MaximumLength(100).When(x => x.Address is not null);
        // May be left blank by the staff web, never missing: the columns are required.
        RuleFor(x => x.Address!.State).NotNull().MaximumLength(100).When(x => x.Address is not null);
        RuleFor(x => x.Address!.ZipCode).NotNull().MaximumLength(20).When(x => x.Address is not null);
        RuleFor(x => x.Address!.Country).NotEmpty().MaximumLength(100).When(x => x.Address is not null);
        RuleFor(x => x.Contact!.Email).NotEmpty().EmailAddress().MaximumLength(256).When(x => x.Contact is not null);
        RuleFor(x => x.Contact!.Website).MaximumLength(500).When(x => x.Contact is not null);
        RuleFor(x => x.Contact!.Phone).Must(BeCallable).WithMessage("The phone number is not valid.")
            .DependentRules(() => RuleFor(x => x.Contact!.Phone).MaximumLength(20)).When(x => x.Contact is not null);
    }

    private const int ShortestPhone = 5;
    private const int LongestPhone = 15;

    /// <summary>A mobile, a landline or a hotline, with the spaces, brackets and dashes people write in it.</summary>
    private static bool BeCallable(string? phone)
    {
        var written = WesternDigits.In(phone ?? "");
        return written.Count(char.IsAsciiDigit) is >= ShortestPhone and <= LongestPhone && written.All(c => char.IsAsciiDigit(c) || "+()- ".Contains(c));
    }
}
