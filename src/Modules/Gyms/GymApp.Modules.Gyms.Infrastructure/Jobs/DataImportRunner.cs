using GymApp.Common.Application.Messaging;
using GymApp.Modules.Gyms.Application.Abstractions;
using GymApp.Modules.Gyms.Domain.Entities;
using GymApp.Modules.Gyms.Domain.Repositories;
using Microsoft.Extensions.Logging;

namespace GymApp.Modules.Gyms.Infrastructure.Jobs;

/// <summary>
/// The import itself: reads the upload, sets aside the rows that cannot be used, hands the rest to
/// the modules that own them and records what happened. Runs in a scope of the upload's gym.
/// </summary>
internal sealed class DataImportRunner
{
    private const int MaxFailureReasonLength = 900;

    private readonly IDataImportJobRepository _jobRepository;
    private readonly DataImportFileProcessor _fileProcessor;
    private readonly DataImportRowCheck _rowCheck;
    private readonly IIntegrationEventPublisher _integrationEvents;
    private readonly IGymsUnitOfWork _unitOfWork;
    private readonly ILogger<DataImportRunner> _logger;

    public DataImportRunner(
        IDataImportJobRepository jobRepository,
        DataImportFileProcessor fileProcessor,
        DataImportRowCheck rowCheck,
        IIntegrationEventPublisher integrationEvents,
        IGymsUnitOfWork unitOfWork,
        ILogger<DataImportRunner> logger)
    {
        _jobRepository = jobRepository;
        _fileProcessor = fileProcessor;
        _rowCheck = rowCheck;
        _integrationEvents = integrationEvents;
        _unitOfWork = unitOfWork;
        _logger = logger;
    }

    public async Task RunAsync(Guid jobId, CancellationToken ct)
    {
        var job = await StartProcessingAsync(jobId, ct);
        if (job is not null)
            await ImportAsync(job, ct);
    }

    public async Task MarkFailedAsync(Guid jobId, string reason, CancellationToken ct)
    {
        var job = await _jobRepository.GetByIdAsync(jobId, ct);
        if (job is null)
            return;

        job.MarkFailed(reason.Length > MaxFailureReasonLength ? reason[..MaxFailureReasonLength] : reason);
        await SaveAsync(job, ct);
    }

    private async Task<DataImportJob?> StartProcessingAsync(Guid jobId, CancellationToken ct)
    {
        var job = await _jobRepository.GetByIdAsync(jobId, ct);
        if (job is null)
        {
            _logger.LogWarning("DataImport job {JobId} not found — skipping.", jobId);
            return null;
        }

        var processingResult = job.MarkProcessing();
        if (processingResult.IsFailure)
        {
            _logger.LogWarning("DataImport job {JobId} cannot transition to Processing: {Error}",
                jobId, processingResult.Error);
            return null;
        }

        await SaveAsync(job, ct);
        return job;
    }

    private async Task ImportAsync(DataImportJob job, CancellationToken ct)
    {
        var parsed = await _rowCheck.SetAsideUnusableRowsAsync(await _fileProcessor.ParseAsync(job, ct), job.GymId, ct);
        var errorReportPath = await _fileProcessor.SaveErrorReportAsync(job.Id, parsed.Errors, ct);

        var successCount = parsed.Members.Count + parsed.Payments.Count
                         + parsed.Packages.Count + parsed.InBodyRecords.Count;

        job.MarkCompleted(
            totalRows: successCount + parsed.Errors.Count,
            successCount,
            failureCount: parsed.Errors.Count,
            errorReportPath);

        // Enqueue onto the outbox; the rows are flushed by the SaveChanges below (same intercepted
        // GymsDbContext, same g{N}_outbox) and delivered durably. Last, so that nothing is delivered
        // for an upload that ends up "Failed" and is uploaded again.
        foreach (var e in parsed.Members) _integrationEvents.Enqueue(e);
        foreach (var e in parsed.Payments) _integrationEvents.Enqueue(e);
        foreach (var e in parsed.Packages) _integrationEvents.Enqueue(e);
        foreach (var e in parsed.InBodyRecords) _integrationEvents.Enqueue(e);

        await SaveAsync(job, ct);

        _logger.LogInformation(
            "DataImport job {JobId} completed: {Success} succeeded, {Fail} failed.",
            job.Id, successCount, parsed.Errors.Count);
    }

    private async Task SaveAsync(DataImportJob job, CancellationToken ct)
    {
        _jobRepository.Update(job);
        await _unitOfWork.SaveChangesAsync(ct);
    }
}
