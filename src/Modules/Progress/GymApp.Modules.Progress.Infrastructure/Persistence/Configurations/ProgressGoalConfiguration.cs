using GymApp.Modules.Progress.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymApp.Modules.Progress.Infrastructure.Persistence.Configurations;

/// <summary>Mirrors <c>ProgressGoalsSchemaPatch</c> (and <c>GoalRoadmapSchemaPatch</c> for the roadmap columns), which adds the table to existing per-gym schemas.</summary>
internal sealed class ProgressGoalConfiguration : IEntityTypeConfiguration<ProgressGoal>
{
    public void Configure(EntityTypeBuilder<ProgressGoal> builder)
    {
        builder.ToTable("progress_goals");

        builder.HasKey(e => e.Id);

        builder.Property(e => e.Id).ValueGeneratedNever();
        builder.Property(e => e.UserId).IsRequired();
        builder.Property(e => e.GymId).IsRequired();

        builder.Property(e => e.Goal)
            .HasConversion<string>()
            .HasMaxLength(20)
            .IsRequired();

        builder.Property(e => e.TargetWeight).HasPrecision(8, 2);
        builder.Property(e => e.SetBy).IsRequired();
        builder.Property(e => e.UpdatedAt).IsRequired();

        // pt.goal_roadmap (mirrors GoalRoadmapSchemaPatch for existing per-gym schemas).
        builder.Property(e => e.EventType).HasConversion<string>().HasMaxLength(20);
        builder.Property(e => e.EventDate);
        builder.Property(e => e.EventLabel).HasMaxLength(40);
        builder.Property(e => e.ExpectedMinKg).HasPrecision(5, 2);
        builder.Property(e => e.ExpectedMaxKg).HasPrecision(5, 2);
        builder.Property(e => e.ExpectedSetBy);
        builder.Property(e => e.ExpectedForGoal).HasConversion<string>().HasMaxLength(20);
        builder.Property(e => e.ExpectedForDate);
        builder.Property(e => e.ExpectedSetAt);
        builder.Ignore(e => e.Event);
        builder.Ignore(e => e.Expected);

        builder.HasIndex(e => new { e.UserId, e.GymId })
            .IsUnique()
            .HasDatabaseName("IX_progress_goals_user_gym");
    }
}
