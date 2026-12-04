// VietExplore.Api — DbContext: AppDbContext
// File: Data/AppDbContext.cs
// Chỉ cấu hình 2 bảng: Users và OtpCodes.

using Microsoft.EntityFrameworkCore;
using VietExplore.Api.Models;

namespace VietExplore.Api.Data;

public sealed class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options)
    {
    }

    public DbSet<User> Users => Set<User>();
    public DbSet<OtpCode> OtpCodes => Set<OtpCode>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        // ---- Bảng Users ----
        modelBuilder.Entity<User>(entity =>
        {
            entity.ToTable("Users");
            entity.HasKey(u => u.Id);
            entity.Property(u => u.Email).IsRequired().HasMaxLength(200);
            entity.HasIndex(u => u.Email).IsUnique(); // 1 email = 1 tài khoản
            entity.Property(u => u.PasswordHash).IsRequired().HasMaxLength(500);
            entity.Property(u => u.FullName).IsRequired().HasMaxLength(200);
            entity.Property(u => u.IsVerified).HasDefaultValue(false);
            entity.Property(u => u.SecurityStamp).IsRequired();
            entity.Property(u => u.CreatedAt).HasDefaultValueSql("SYSUTCDATETIME()");
        });

        // ---- Bảng OtpCodes ----
        modelBuilder.Entity<OtpCode>(entity =>
        {
            // Gộp tên bảng + check constraint trong 1 lần gọi ToTable duy nhất.
            // Gọi ToTable 2 lần riêng biệt có thể làm mất tên bảng "OtpCodes".
            entity.ToTable("OtpCodes", t => t.HasCheckConstraint("CK_OtpCodes_Purpose",
                "[Purpose] IN ('register', 'reset_password')"));
            entity.HasKey(o => o.Id);
            entity.Property(o => o.Email).IsRequired().HasMaxLength(200);
            entity.Property(o => o.Purpose).IsRequired().HasMaxLength(20);
            entity.Property(o => o.CodeHash).IsRequired().HasMaxLength(128);
            entity.Property(o => o.Attempts).HasDefaultValue(0);
            entity.Property(o => o.IsUsed).HasDefaultValue(false);
            entity.Property(o => o.CreatedAt).HasDefaultValueSql("SYSUTCDATETIME()");

            // Tìm mã mới nhất của 1 email + 1 loại cho nhanh.
            entity.HasIndex(o => new { o.Email, o.Purpose, o.IsUsed, o.CreatedAt });

            // Quan hệ User 1 - n OtpCode, xoá user thì xoá OTP kèm theo.
            entity.HasOne(o => o.User)
                .WithMany(u => u.OtpCodes)
                .HasForeignKey(o => o.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }
}
