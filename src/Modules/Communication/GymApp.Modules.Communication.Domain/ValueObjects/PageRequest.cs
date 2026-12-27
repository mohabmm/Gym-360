namespace GymApp.Modules.Communication.Domain.ValueObjects;

/// <summary>A 1-based page number and page size for paged repository reads.</summary>
public sealed record PageRequest(int Page, int PageSize)
{
    private const int LargestPage = 200;

    // Page 0 or an empty page is not a question SQL Server can answer (it was a server error).
    public int Skip => (Math.Max(Page, 1) - 1) * Take;

    public int Take => Math.Clamp(PageSize, 1, LargestPage);
}
