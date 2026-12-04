// VietExplore.Api — Model User (bảng Users)
// File: Models/User.cs

using System.ComponentModel.DataAnnotations;

namespace VietExplore.Api.Models;

public sealed class User
{
    public int Id { get; set; }

    [Required, MaxLength(200), EmailAddress]
    public string Email { get; set; } = string.Empty; // duy nhất, lưu chữ thường

    [Required, MaxLength(500)]
    public string PasswordHash { get; set; } = string.Empty; // BCrypt, không lưu mật khẩu gốc

    [Required, MaxLength(200)]
    public string FullName { get; set; } = string.Empty;

    /// <summary>false cho tới khi verify OTP đăng ký thành công.</summary>
    public bool IsVerified { get; set; } = false;

    /// <summary>
    /// Đổi mỗi lần đổi mật khẩu — dùng để vô hiệu hoá reset token / phiên cũ.
    /// Reset token ký HMAC có chứa stamp này, đổi mật khẩu xong stamp đổi thì token cũ hết hiệu lực.
    /// </summary>
    public Guid SecurityStamp { get; set; } = Guid.NewGuid();

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? PasswordChangedAt { get; set; }

    public ICollection<OtpCode> OtpCodes { get; set; } = new List<OtpCode>();
}
