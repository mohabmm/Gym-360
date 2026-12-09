using GymApp.Modules.Progress.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymApp.Modules.Progress.Infrastructure.Persistence.Configurations;

/// <summary>pt.success_stories. Mirrors <c>SuccessStoriesSchemaPatch</c>, which adds the table to existing per-gym schemas.</summary>
internal sealed class SuccessStoryConfiguration : IEntityTypeConfiguration<SuccessStory>
{
    public void Configure(EntityTypeBuilder<SuccessStory> builder)
    {
        builder.ToTable("success_stories");
        builder.HasKey(e => e.Id);
        builder.Property(e => e.Id).ValueGeneratedNever();
        builder.Property(e => e.UserId).IsRequired();
        builder.Property(e => e.GymId).IsRequired();
        builder.Property(e => e.TrainerId);
        builder.Property(e => e.Goal).HasConversion<string>().HasMaxLength(20);
        builder.Property(e => e.BeforePhotoId).IsRequired();
        builder.Property(e => e.AfterPhotoId).IsRequired();
        builder.Property(e => e.Weeks).IsRequired();
        builder.Property(e => e.WeightChangeKg).HasPrecision(6, 2);
        builder.Property(e => e.DisplayName).HasMaxLength(SuccessStory.MaxNameLength);
        builder.Property(e => e.ConsentText).HasMaxLength(SuccessStory.MaxConsentLength).IsRequired();
        builder.Property(e => e.ConsentGrantedAt).IsRequired();
        builder.Property(e => e.Status).HasConversion<string>().HasMaxLength(20).IsRequired();
        builder.Property(e => e.ModeratedBy);
        builder.Property(e => e.ModeratedAt);
        builder.Property(e => e.WithdrawnAt);
        builder.Property(e => e.CreatedAt).IsRequired();
        builder.Ignore(e => e.IsLive);

        builder.HasIndex(e => new { e.GymId, e.Status }).HasDatabaseName("IX_success_stories_gym_status");
        builder.HasIndex(e => new { e.UserId, e.GymId }).HasDatabaseName("IX_success_stories_user_gym");
    }
}
