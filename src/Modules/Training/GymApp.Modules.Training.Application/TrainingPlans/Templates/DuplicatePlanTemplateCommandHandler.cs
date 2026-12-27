using GymApp.Common.Application.Messaging;
using GymApp.Common.Domain;
using GymApp.Modules.Training.Application.Abstractions;
using GymApp.Modules.Training.Domain.Entities;
using GymApp.Modules.Training.Domain.Errors;
using GymApp.Modules.Training.Domain.Repositories;
using GymApp.Modules.Training.Domain.ValueObjects;

namespace GymApp.Modules.Training.Application.TrainingPlans.Templates;

internal sealed class DuplicatePlanTemplateCommandHandler : ICommandHandler<DuplicatePlanTemplateCommand, PlanTemplateDto>
{
    private readonly PlanAccess _access;
    private readonly IPlanTemplateRepository _templates;
    private readonly ITrainingUnitOfWork _unitOfWork;

    public DuplicatePlanTemplateCommandHandler(PlanAccess access, IPlanTemplateRepository templates, ITrainingUnitOfWork unitOfWork)
    {
        _access = access;
        _templates = templates;
        _unitOfWork = unitOfWork;
    }

    public async Task<Result<PlanTemplateDto>> Handle(DuplicatePlanTemplateCommand request, CancellationToken cancellationToken)
    {
        var source = await FindSourceAsync(request, cancellationToken);
        if (source.IsFailure)
            return Result.Failure<PlanTemplateDto>(source.Error);

        var content = Renamed(source.Value, request);
        if (content.IsFailure)
            return Result.Failure<PlanTemplateDto>(content.Error);
        var copy = CreatePlanTemplateCommandHandler.NewTemplate(request.Actor, request.AsGymTemplate, content.Value);
        await _templates.AddAsync(copy, cancellationToken);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return Result.Success(copy.ToDto(canEdit: true));
    }

    /// <summary>The template to copy, when plans are on and this person may copy it to where they asked.</summary>
    private async Task<Result<PlanTemplate>> FindSourceAsync(DuplicatePlanTemplateCommand request, CancellationToken cancellationToken)
    {
        var enabled = await _access.EnsureEnabledAsync(request.Actor.GymId, cancellationToken);
        if (enabled.IsFailure)
            return Result.Failure<PlanTemplate>(enabled.Error);
        if (request.AsGymTemplate && !request.Actor.IsGymManager)
            return Result.Failure<PlanTemplate>(TrainingPlanErrors.TemplateForbidden);

        var source = await _templates.GetByIdAsync(request.Actor.GymId, request.TemplateId, cancellationToken);
        return source is not null && CanCopy(source, request.Actor)
            ? Result.Success(source)
            : Result.Failure<PlanTemplate>(TrainingPlanErrors.TemplateNotFound);
    }

    private static Result<PlanContent> Renamed(PlanTemplate source, DuplicatePlanTemplateCommand request) =>
        PlanContentFactory.Renamed(source.Content, request.Name ?? PlanContentFactory.CopyName(source.Name), request.NameAr ?? source.NameAr);

    // Managers may copy any live template of the gym; coaches the ones they can see.
    private static bool CanCopy(PlanTemplate source, PlanActor actor) =>
        actor.IsGymManager ? !source.IsArchived : source.IsAvailableTo(actor.AsTemplateUser);
}
