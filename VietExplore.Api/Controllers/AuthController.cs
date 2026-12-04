// VietExplore.Api — AuthController
// File: Controllers/AuthController.cs
// Endpoints: register / verify-otp / resend-otp / forgot-password / reset-password
// Mọi thông báo lỗi bằng tiếng Việt, dạng { error, message }.

using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using VietExplore.Api.Data;
using VietExplore.Api.Models;
using VietExplore.Api.Services;

namespace VietExplore.Api.Controllers;

[ApiController]
[Route("api/auth")]
public sealed class AuthController : ControllerBase
{
    private readonly AppDbContext _db;
    private readonly IOtpService _otp;
    private readonly IResetTokenService _resetTokens;

    public AuthController(AppDbContext db, IOtpService otp, IResetTokenService resetTokens)
    {
        _db = db;
        _otp = otp;
        _resetTokens = resetTokens;
    }

    public sealed record RegisterRequest(
        [Required, EmailAddress] string Email,
        [Required, MinLength(8)] string Password,
        [Required, MaxLength(200)] string FullName);

    public sealed record VerifyOtpRequest(
        [Required, EmailAddress] string Email,
        [Required, StringLength(6, MinimumLength = 6)] string Code,
        [Required] string Purpose); // "register" | "reset_password"

    public sealed record ResendOtpRequest(
        [Required, EmailAddress] string Email,
        [Required] string Purpose);

    public sealed record ForgotPasswordRequest([Required, EmailAddress] string Email);

    public sealed record ResetPasswordRequest(
        [Required, EmailAddress] string Email,
        [Required] string ResetToken,
        [Required, MinLength(8)] string NewPassword);

    private static string Norm(string email) => email.Trim().ToLowerInvariant();

    [HttpPost("register")]
    public async Task<IActionResult> Register([FromBody] RegisterRequest req, CancellationToken ct)
    {
        if (!ModelState.IsValid) return BadRequest(new { error = "invalid_input", message = "Email hoặc mật khẩu không hợp lệ. Mật khẩu tối thiểu 8 ký tự." });
        var email = Norm(req.Email);

        var existing = await _db.Users.FirstOrDefaultAsync(u => u.Email == email, ct);
        if (existing is not null && existing.IsVerified)
            return Conflict(new { error = "email_exists", message = "Email này đã được đăng ký. Vui lòng đăng nhập hoặc dùng Quên mật khẩu." });

        if (existing is not null)
        {
            existing.PasswordHash = BCrypt.Net.BCrypt.HashPassword(req.Password);
            existing.FullName = req.FullName.Trim();
        }
        else
        {
            _db.Users.Add(new User
            {
                Email = email,
                PasswordHash = BCrypt.Net.BCrypt.HashPassword(req.Password),
                FullName = req.FullName.Trim(),
                IsVerified = false,
                SecurityStamp = Guid.NewGuid(),
                CreatedAt = DateTime.UtcNow,
            });
        }
        await _db.SaveChangesAsync(ct);

        var wait = await _otp.SendOtpAsync(email, "register", ct);
        if (wait > 0)
            return StatusCode(429, new { error = "too_many_requests", message = $"Vui lòng chờ {wait} giây trước khi gửi lại mã.", retryAfterSeconds = wait });

        return StatusCode(201, new { message = "Đã gửi mã OTP 6 số về Gmail của bạn. Mã có hiệu lực trong 5 phút." });
    }

    [HttpPost("verify-otp")]
    public async Task<IActionResult> VerifyOtp([FromBody] VerifyOtpRequest req, CancellationToken ct)
    {
        if (!ModelState.IsValid) return BadRequest(new { error = "invalid_input", message = "Mã OTP phải gồm 6 chữ số." });
        var email = Norm(req.Email);
        var purpose = req.Purpose.Trim().ToLowerInvariant();

        var result = await _otp.VerifyOtpAsync(email, req.Code, purpose, ct);
        switch (result.Status)
        {
            case OtpVerifyStatus.NotFound:
                return BadRequest(new { error = "otp_not_found", message = "Không tìm thấy mã OTP. Vui lòng bấm Gửi lại mã." });
            case OtpVerifyStatus.Expired:
                return BadRequest(new { error = "otp_expired", message = "Mã OTP đã hết hạn (5 phút). Vui lòng bấm Gửi lại mã để nhận mã mới." });
            case OtpVerifyStatus.TooManyAttempts:
                return BadRequest(new { error = "otp_locked", message = "Bạn đã nhập sai quá 5 lần. Mã này đã bị vô hiệu hoá, vui lòng gửi mã mới." });
            case OtpVerifyStatus.InvalidCode:
                return BadRequest(new { error = "otp_invalid", message = $"Mã OTP không đúng. Bạn còn {result.AttemptsLeft} lần thử." });
        }

        if (purpose == "register")
        {
            var user = await _db.Users.FirstOrDefaultAsync(u => u.Email == email, ct);
            if (user is null) return BadRequest(new { error = "user_not_found", message = "Không tìm thấy tài khoản với email này." });
            user.IsVerified = true;
            await _db.SaveChangesAsync(ct);
            return Ok(new { message = "Xác thực thành công. Tài khoản của bạn đã được kích hoạt, bạn có thể đăng nhập." });
        }

        var resetUser = await _db.Users.FirstOrDefaultAsync(u => u.Email == email, ct);
        if (resetUser is null) return BadRequest(new { error = "user_not_found", message = "Không tìm thấy tài khoản với email này." });
        var resetToken = _resetTokens.CreateToken(resetUser);
        return Ok(new { message = "Xác thực OTP thành công. Bạn có thể đặt mật khẩu mới.", resetToken, expiresInMinutes = 15 });
    }

    [HttpPost("resend-otp")]
    public async Task<IActionResult> ResendOtp([FromBody] ResendOtpRequest req, CancellationToken ct)
    {
        if (!ModelState.IsValid) return BadRequest(new { error = "invalid_input", message = "Email hoặc loại OTP không hợp lệ." });
        var email = Norm(req.Email);
        var purpose = req.Purpose.Trim().ToLowerInvariant();

        var user = await _db.Users.FirstOrDefaultAsync(u => u.Email == email, ct);
        if (purpose == "register")
        {
            if (user is null) return NotFound(new { error = "user_not_found", message = "Không tìm thấy tài khoản với email này. Vui lòng đăng ký trước." });
            if (user.IsVerified) return BadRequest(new { error = "already_verified", message = "Tài khoản này đã được kích hoạt, bạn có thể đăng nhập." });
        }
        else if (user is null || !user.IsVerified)
        {
            return Ok(new { message = "Nếu email tồn tại, mã OTP mới đã được gửi." });
        }

        var wait = await _otp.SendOtpAsync(email, purpose, ct);
        if (wait > 0)
            return StatusCode(429, new { error = "too_many_requests", message = $"Vui lòng chờ {wait} giây trước khi gửi lại mã.", retryAfterSeconds = wait });
        return Ok(new { message = "Đã gửi lại mã OTP mới về Gmail của bạn. Mã có hiệu lực trong 5 phút." });
    }

    [HttpPost("forgot-password")]
    public async Task<IActionResult> ForgotPassword([FromBody] ForgotPasswordRequest req, CancellationToken ct)
    {
        if (!ModelState.IsValid) return BadRequest(new { error = "invalid_input", message = "Email không hợp lệ." });
        var email = Norm(req.Email);

        var user = await _db.Users.FirstOrDefaultAsync(u => u.Email == email, ct);
        if (user is null || !user.IsVerified)
            return Ok(new { message = "Nếu email tồn tại, mã OTP đã được gửi về Gmail của bạn." });

        var wait = await _otp.SendOtpAsync(email, "reset_password", ct);
        if (wait > 0)
            return StatusCode(429, new { error = "too_many_requests", message = $"Vui lòng chờ {wait} giây trước khi gửi lại mã.", retryAfterSeconds = wait });
        return Ok(new { message = "Nếu email tồn tại, mã OTP đã được gửi về Gmail của bạn." });
    }

    [HttpPost("reset-password")]
    public async Task<IActionResult> ResetPassword([FromBody] ResetPasswordRequest req, CancellationToken ct)
    {
        if (!ModelState.IsValid) return BadRequest(new { error = "invalid_input", message = "Mật khẩu mới tối thiểu 8 ký tự." });
        var email = Norm(req.Email);

        var user = await _resetTokens.ValidateTokenAsync(email, req.ResetToken, ct);
        if (user is null)
            return BadRequest(new { error = "invalid_reset_token", message = "Mã đặt lại mật khẩu không đúng, đã hết hạn (15 phút) hoặc đã được dùng. Vui lòng làm lại bước Quên mật khẩu." });

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(req.NewPassword);
        user.PasswordChangedAt = DateTime.UtcNow;
        user.SecurityStamp = Guid.NewGuid(); // token cũ hết hiệu lực ngay, đăng xuất phiên cũ
        user.IsVerified = true;
        await _db.SaveChangesAsync(ct);

        await _otp.InvalidateOtpsAsync(email, "reset_password", ct);
        await _otp.InvalidateOtpsAsync(email, "register", ct);

        return Ok(new { message = "Đổi mật khẩu thành công. Vui lòng đăng nhập lại bằng mật khẩu mới." });
    }
}
