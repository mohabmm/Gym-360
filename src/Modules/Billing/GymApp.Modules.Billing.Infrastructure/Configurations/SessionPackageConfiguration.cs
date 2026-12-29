using GymApp.Modules.Billing.Domain.Entities;
using GymApp.Modules.Billing.Domain.Enums;
using GymApp.Modules.Billing.Domain.ValueObjects;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace GymApp.Modules.Billing.Infrastructure.Configurations;

internal sealed class SessionPackageConfiguration : IEntityTypeConfiguration<SessionPackage>
{
    public void Configure(EntityTypeBuilder<SessionPackage> builder)
    {
        builder.ToTable("session_packages");

        builder.HasKey(sp => sp.Id);

        builder.Property(sp => sp.Id)
            .ValueGeneratedNever();

        builder.Property(sp => sp.GymId)
            .IsRequired();

        builder.Property(sp => sp.TrainerId)
            .IsRequired();

        builder.Property(sp => sp.MemberId)
            .IsRequired();

        builder.Property(sp => sp.TemplateId)
            .IsRequired();

        builder.Property(sp => sp.Name)
            .HasMaxLength(200)
            .IsRequired();

        builder.Property(sp => sp.TotalSessions)
            .IsRequired();

        // A session is counted by a job while the desk may be cancelling what is left: the second of the
        // two to save looks again instead of writing over the first.
        builder.Property(sp => sp.RemainingSessions)
            .IsConcurrencyToken()
            .IsRequired();

        builder.OwnsOne(sp => sp.PricePerSession, price => PriceColumns(price, "price_per_session"));
        builder.OwnsOne(sp => sp.TotalPrice, price => PriceColumns(price, "total_price"));

        builder.Property(sp => sp.Status)
            .HasConversion<string>()
            .HasMaxLength(20)
            .IsConcurrencyToken()
            .IsRequired();

        CorrectionColumns(builder);

        builder.Property(sp => sp.ExpiresAt);

        TrialColumns(builder);

        builder.Property(sp => sp.NotPaidYet)
            .HasDefaultValue(false)
            .IsRequired();

        builder.Property(sp => sp.SoldByTrainerId);

        builder.Property(sp => sp.AssignedBy)
            .IsRequired();

        builder.Property(sp => sp.CreatedAt)
            .IsRequired();

        builder.HasMany(sp => sp.UsageHistory)
            .WithOne()
            .HasForeignKey(pu => pu.SessionPackageId)
            .OnDelete(DeleteBehavior.Cascade);

        builder.HasIndex(sp => sp.GymId);
        builder.HasIndex(sp => sp.MemberId);
        builder.HasIndex(sp => sp.TrainerId);
    }

    /// <summary>A free trial, what was already said about it, and the plan its coach sent after it.</summary>
    private static void TrialColumns(EntityTypeBuilder<SessionPackage> builder)
    {
        builder.Property(sp => sp.IsTrial)
            .HasDefaultValue(false)
            .IsRequired();

        builder.Property(sp => sp.ExhaustedAt);

        builder.Property(sp => sp.MilestonesSent)
            .HasDefaultValue(0)
            .IsRequired();

        builder.Property(sp => sp.RecapNote)
            .HasMaxLength(500);

        builder.Property(sp => sp.RecommendedSessions);
        builder.Property(sp => sp.RecapSentAt);
    }

    /// <summary>What was left cancelled, or the price put right, by the desk.</summary>
    private static void CorrectionColumns(EntityTypeBuilder<SessionPackage> builder)
    {
        builder.Property(sp => sp.CancelledSessions)
            .IsConcurrencyToken()
            .HasDefaultValue(0)
            .IsRequired();

        builder.Property(sp => sp.MoneyChanges)
            .IsConcurrencyToken()
            .HasDefaultValue(0)
            .IsRequired();

        builder.Property(sp => sp.CancelledAt);
        builder.Property(sp => sp.CancelledBy);
        builder.Property(sp => sp.CancelReason).HasMaxLength(500);

        builder.Property(sp => sp.PriceBefore).HasColumnType("decimal(10,2)");
        builder.Property(sp => sp.PriceCorrectedAt);
        builder.Property(sp => sp.PriceCorrectedBy);
        builder.Property(sp => sp.PriceCorrectionReason).HasMaxLength(500);
    }

    private static void PriceColumns(OwnedNavigationBuilder<SessionPackage, Money> price, string column)
    {
        price.Property(m => m.Amount)
            .HasColumnName($"{column}_amount")
            .HasColumnType("decimal(10,2)")
            .IsRequired();

        price.Property(m => m.Currency)
            .HasColumnName($"{column}_currency")
            .HasMaxLength(3)
            .HasDefaultValue("EGP")
            .IsRequired();
    }
}
