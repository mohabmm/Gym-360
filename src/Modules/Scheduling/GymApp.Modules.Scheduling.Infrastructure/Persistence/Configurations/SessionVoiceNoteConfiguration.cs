using GymApp.Modules.Scheduling.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymApp.Modules.Scheduling.Infrastructure.Persistence.Configurations;

internal sealed class SessionVoiceNoteConfiguration : IEntityTypeConfiguration<SessionVoiceNote>
{
    public void Configure(EntityTypeBuilder<SessionVoiceNote> builder)
    {
        builder.ToTable("session_voice_notes");

        builder.HasKey(e => e.Id);

        builder.Property(e => e.Id).ValueGeneratedNever();

        builder.Property(e => e.SessionId).IsRequired();
        builder.Property(e => e.GymId).IsRequired();
        builder.Property(e => e.TrainerId).IsRequired();
        builder.Property(e => e.MemberId).IsRequired();

        builder.Property(e => e.StorageKey)
            .HasMaxLength(200)
            .IsRequired();

        builder.Property(e => e.ContentType)
            .HasMaxLength(50)
            .IsRequired();

        builder.Property(e => e.DurationSeconds).IsRequired();

        builder.Property(e => e.Transcript)
            .HasMaxLength(SessionVoiceNote.MaxTranscriptLength);

        builder.Property(e => e.TranscriptStatus)
            .HasConversion<string>()
            .HasMaxLength(20)
            .IsRequired();

        builder.Property(e => e.TranscriptEdited).IsRequired();

        builder.Property(e => e.CreatedAt).IsRequired();
        builder.Property(e => e.UpdatedAt);

        builder.HasIndex(e => e.SessionId).IsUnique();
        builder.HasIndex(e => e.MemberId);

        builder.HasOne<Session>()
            .WithMany()
            .HasForeignKey(e => e.SessionId)
            .OnDelete(DeleteBehavior.Cascade);
    }
}
