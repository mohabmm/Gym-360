using GymApp.Modules.Scheduling.Domain.Entities;
using GymApp.Modules.Scheduling.Domain.Enums;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Microsoft.EntityFrameworkCore;

namespace GymApp.Modules.Scheduling.Infrastructure.Persistence.Configurations;

internal sealed class SessionConfiguration : IEntityTypeConfiguration<Session>
{
    public void Configure(EntityTypeBuilder<Session> builder)
    {
        builder.ToTable("sessions");

        builder.HasKey(e => e.Id);

        builder.Property(e => e.Id)
            .ValueGeneratedNever();

        builder.Property(e => e.GymId)
            .IsRequired();

        builder.Property(e => e.TrainerId)
            .IsRequired();

        builder.Property(e => e.MemberId)
            .IsRequired();

        builder.Property(e => e.ScheduledDate)
            .IsRequired();

        builder.Property(e => e.ScheduledTime)
            .IsRequired();

        builder.Property(e => e.DurationMinutes)
            .IsRequired();

        builder.Property(e => e.SessionType)
            .HasConversion<string>()
            .HasMaxLength(30)
            .IsRequired();

        ConfigureLabels(builder);

        builder.Property(e => e.Status)
            .HasConversion<string>()
            .HasMaxLength(30)
            .IsConcurrencyToken()
            .IsRequired();

        builder.Property(e => e.IsRecurring)
            .IsRequired()
            .HasDefaultValue(false);

        builder.Property(e => e.RecurrenceRule)
            .HasMaxLength(200);

        builder.Property(e => e.CancellationReason)
            .HasMaxLength(500);

        builder.Property(e => e.CreatedAt)
            .IsRequired();

        builder.Property(e => e.IsQuickLog)
            .IsRequired()
            .HasDefaultValue(false);

        ConfigureWhatTheMemberSaid(builder);

        builder.HasOne(e => e.TrainerLog)
            .WithOne()
            .HasForeignKey<TrainerLog>(t => t.SessionId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasOne(e => e.MemberLog)
            .WithOne()
            .HasForeignKey<MemberLog>(m => m.SessionId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasMany(e => e.ExerciseLogs)
            .WithOne()
            .HasForeignKey(l => l.SessionId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.Metadata
            .FindNavigation(nameof(Session.ExerciseLogs))!
            .SetPropertyAccessMode(PropertyAccessMode.Field);

        builder.HasIndex(e => new { e.TrainerId, e.ScheduledDate })
            .HasDatabaseName("IX_sessions_trainer_date");

        builder.HasIndex(e => new { e.MemberId, e.ScheduledDate })
            .HasDatabaseName("IX_sessions_member_date");

        builder.HasIndex(e => new { e.GymId, e.Status })
            .HasDatabaseName("IX_sessions_gym_status");
    }

    private static void ConfigureWhatTheMemberSaid(EntityTypeBuilder<Session> builder)
    {
        // The desk, the owner and the coach take one session back at the same moment: the first one does,
        // and the others look again, so the member is told once.
        builder.Property(e => e.MemberConfirmation)
            .IsConcurrencyToken()
            .IsRequired()
            .HasDefaultValue(MemberConfirmationStatus.None);

        builder.Property(e => e.MemberRespondedAt);

        builder.Property(e => e.DisputeReason)
            .HasMaxLength(500);

        builder.Property(e => e.TakenBackBy);
    }

    private static void ConfigureLabels(EntityTypeBuilder<Session> builder)
    {
        builder.Property(e => e.Focus)
            .HasMaxLength(500);

        builder.Property(e => e.DayLabel)
            .HasMaxLength(Session.MaxDayLabelLength);
    }
}
