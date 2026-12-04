// VietExplore.Api — Model OtpCode (bảng OtpCodes)
// File: Models/OtpCode.cs
// OTP chỉ lưu dạng hash HMAC-SHA256, KHÔNG lưu mã 6 số plaintext.

using System.ComponentModel.DataAnnotations;

namespace VietExplore.Api.Models;

public sealed class OtpCode
{
    public int Id { get; set; }

    [Required, MaxLength(200)]
    public string Email { get; set; } = string.Empty; // email nhận OTP, chữ thường

    /// <summary>"register" hoặc "reset_password"</summary>
    [Required, MaxLength(20)]
    public string Purpose { get; set; } = "register";

    [Required, MaxLength(128)]
    public string CodeHash { get; set; } = string.Empty; // HMAC-SHA256 base64 của mã 6 số

    /// <summary>Thời gian hết hạn = lúc tạo + 5 phút.</summary>
    public DateTime ExpiresAt { get; set; }

    /// <summary>Số lần nhập sai. Sai 5 lần thì mã bị vô hiệu hoá (IsUsed = true).</summary>
    public int Attempts { get; set; } = 0;

    /// <summary>true khi đã dùng thành công, hết hạn, sai quá 5 lần, hoặc bị mã mới thay thế.</summary>
    public bool IsUsed { get; set; } = false;

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    /// <summary>Lần gửi mail gần nhất — dùng để chặn gửi lại trong 60 giây.</summary>
    public DateTime LastSentAt { get; set; } = DateTime.UtcNow;

    // Khóa ngoại tới User (không bắt buộc: OTP đăng ký có thể gửi trước khi user verify,
    // nhưng user đã được tạo ở bước register nên thường có UserId).
    public int? UserId { get; set; }
    public User? User { get; set; }
}
