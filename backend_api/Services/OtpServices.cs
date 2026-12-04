// HealthCareApi — Gmail SMTP + OTP lưu DB (gộp từ VietExplore.Api)
// File: Services/OtpServices.cs
//
// GmailSmtpEmailService thay thế EmailService giả trước đây (chỉ ghi log, không gửi mail).
// Nó vẫn implement IEmailService cũ (SendVerificationEmailAsync / SendPasswordResetEmailAsync)
// nên AuthController cũ gọi được mà không đổi chữ ký, chỉ khác là mail gửi thật qua Gmail.
//
// IOtpService: sinh / gửi / verify OTP 6 số, hash HMAC-SHA256, hạn 5 phút,
// sai 5 lần thì khoá mã, gửi lại cách nhau tối thiểu 60 giây.
//
// Cấu hình trong Program.cs:
//   builder.Services.Configure<SmtpOptions>(builder.Configuration.GetSection("Smtp"));
//   builder.Services.Configure<EmailVerificationOptions>(builder.Configuration.GetSection("EmailVerification"));
//   builder.Services.AddScoped<IEmailService, GmailSmtpEmailService>(); // thay EmailService cũ
//   builder.Services.AddScoped<IOtpService, OtpService>();
// Secret chỉ qua biến môi trường Smtp__Secret và EmailVerification__OtpHmacKey.

using System.Net;
using System.Net.Mail;
using System.Security.Cryptography;
using System.Text;
using HealthCareApi.Data;
using HealthCareApi.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace HealthCareApi.Services;

public sealed class SmtpOptions
{
    public string Host { get; set; } = "smtp.gmail.com";
    public int Port { get; set; } = 587;
    public string Username { get; set; } = string.Empty; // Gmail gửi OTP
    public string Sender { get; set; } = string.Empty;   // mặc định = Username
    public string Secret { get; set; } = string.Empty;   // mật khẩu ứng dụng Gmail, chỉ qua env Smtp__Secret
}

public sealed class EmailVerificationOptions
{
    public string OtpHmacKey { get; set; } = string.Empty; // base64 32 byte, qua env EmailVerification__OtpHmacKey
    public int OtpExpiryMinutes { get; set; } = 5;
    public int MaxAttempts { get; set; } = 5;
    public int ResendCooldownSeconds { get; set; } = 60;
}

public sealed class GmailSmtpEmailService : IEmailService
{
    private readonly SmtpOptions _opt;
    private readonly ILogger<GmailSmtpEmailService> _logger;

    public GmailSmtpEmailService(IOptions<SmtpOptions> opt, ILogger<GmailSmtpEmailService> logger)
    {
        _opt = opt.Value;
        _logger = logger;
    }

    public Task SendVerificationEmailAsync(string toEmail, string code, CancellationToken ct = default)
        => SendOtpAsync(toEmail, code, "register", ct);

    public Task SendPasswordResetEmailAsync(string toEmail, string token, CancellationToken ct = default)
        => SendOtpAsync(toEmail, token, "reset_password", ct);

    private async Task SendOtpAsync(string toEmail, string otp, string purpose, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(_opt.Username) || string.IsNullOrWhiteSpace(_opt.Secret))
            throw new InvalidOperationException(
                "Chưa cấu hình Gmail. Đặt biến môi trường Smtp__Username và Smtp__Secret (mật khẩu ứng dụng Gmail).");

        var password = _opt.Secret.Replace(" ", "").Trim();
        var sender = string.IsNullOrWhiteSpace(_opt.Sender) ? _opt.Username : _opt.Sender;
        var action = purpose == "reset_password" ? "đặt lại mật khẩu" : "đăng ký tài khoản";

        using var message = new MailMessage
        {
            From = new MailAddress(sender, "HealthCare Store"),
            Subject = $"[HealthCare Store] Mã OTP {action}: {otp}",
            Body = BuildHtml(otp, action),
            IsBodyHtml = true,
        };
        message.To.Add(toEmail);

        using var client = new SmtpClient(_opt.Host, _opt.Port)
        {
            EnableSsl = true, // Gmail: smtp.gmail.com:587 + STARTTLS
            Credentials = new NetworkCredential(_opt.Username, password),
            Timeout = 15_000,
        };
        await client.SendMailAsync(message, ct);
        _logger.LogInformation("[EMAIL] Đã gửi OTP {Purpose} tới {Email}", purpose, toEmail);
    }

    private static string BuildHtml(string otp, string action) => $$"""
        <!DOCTYPE html>
        <html lang="vi"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Mã OTP HealthCare Store</title></head>
        <body style="margin:0;padding:0;background:#f2f4f7;font-family:Arial,Helvetica,sans-serif;">
        <div style="max-width:480px;margin:0 auto;padding:24px 16px;">
          <div style="background:#ffffff;border-radius:12px;padding:28px 24px;text-align:center;">
            <div style="font-size:22px;font-weight:700;color:#0f766e;">HealthCare Store</div>
            <p style="color:#334155;font-size:15px;line-height:1.6;margin:20px 0 8px;">
              Mã OTP {{action}} của bạn là:
            </p>
            <div style="font-size:36px;font-weight:800;letter-spacing:10px;color:#0f766e;
                        background:#f0fdfa;border:1px dashed #0f766e;border-radius:10px;
                        padding:14px 8px;margin:12px 0;">{{otp}}</div>
            <p style="color:#64748b;font-size:13px;line-height:1.6;">
              Mã có hiệu lực trong <b>5 phút</b> và chỉ dùng được <b>1 lần</b>.<br>
              Không chia sẻ mã này cho bất kỳ ai.
            </p>
            <p style="color:#94a3b8;font-size:12px;margin-top:20px;">
              Nếu bạn không yêu cầu mã này, hãy bỏ qua email này.
            </p>
          </div>
        </div></body></html>
        """;
}

public enum OtpVerifyStatus { Success, NotFound, InvalidCode, Expired, TooManyAttempts }

public sealed record OtpVerifyResult(OtpVerifyStatus Status, int AttemptsLeft);

public interface IOtpService
{
    /// <summary>Trả số giây phải chờ nếu đang trong 60s cooldown, 0 nếu đã gửi.</summary>
    Task<int> SendOtpAsync(string email, string purpose, CancellationToken ct = default);
    Task<OtpVerifyResult> VerifyOtpAsync(string email, string code, string purpose, CancellationToken ct = default);
    Task InvalidateOtpsAsync(string email, string purpose, CancellationToken ct = default);
}

public sealed class OtpService : IOtpService
{
    private readonly AppDbContext _db;
    private readonly IEmailService _sender;
    private readonly EmailVerificationOptions _opt;
    private readonly byte[] _hmacKey;

    public OtpService(AppDbContext db, IEmailService sender, IOptions<EmailVerificationOptions> opt)
    {
        _db = db;
        _sender = sender;
        _opt = opt.Value;
        if (string.IsNullOrWhiteSpace(_opt.OtpHmacKey))
            throw new InvalidOperationException("Chưa cấu hình EmailVerification__OtpHmacKey (base64, 32 byte).");
        try { _hmacKey = Convert.FromBase64String(_opt.OtpHmacKey); }
        catch (FormatException) { throw new InvalidOperationException("EmailVerification__OtpHmacKey không phải base64 hợp lệ."); }
        if (_hmacKey.Length < 16)
            throw new InvalidOperationException("EmailVerification__OtpHmacKey quá ngắn, cần ít nhất 16 byte.");
    }

    public async Task<int> SendOtpAsync(string email, string purpose, CancellationToken ct = default)
    {
        email = email.Trim().ToLowerInvariant();
        purpose = NormalizePurpose(purpose);

        var latest = await _db.OtpCodes
            .Where(o => o.Email == email && o.Purpose == purpose && !o.IsUsed)
            .OrderByDescending(o => o.CreatedAt)
            .FirstOrDefaultAsync(ct);

        if (latest is not null)
        {
            var wait = (int)(latest.LastSentAt.AddSeconds(_opt.ResendCooldownSeconds) - DateTime.UtcNow).TotalSeconds;
            if (wait > 0) return wait;
            latest.IsUsed = true;
        }

        var otp = RandomNumberGenerator.GetInt32(0, 1_000_000).ToString("D6");
        var now = DateTime.UtcNow;
        var userId = await _db.Users.Where(u => u.Email == email).Select(u => (int?)u.Id).FirstOrDefaultAsync(ct);
        _db.OtpCodes.Add(new OtpCode
        {
            Email = email,
            Purpose = purpose,
            CodeHash = Hash(email, purpose, otp),
            ExpiresAt = now.AddMinutes(_opt.OtpExpiryMinutes),
            Attempts = 0,
            IsUsed = false,
            CreatedAt = now,
            LastSentAt = now,
            UserId = userId,
        });
        await _db.SaveChangesAsync(ct);

        try
        {
            // Gửi qua IEmailService (giờ là Gmail thật). purpose "register" dùng
            // SendVerificationEmailAsync, "reset_password" dùng SendPasswordResetEmailAsync.
            if (purpose == "reset_password")
                await _sender.SendPasswordResetEmailAsync(email, otp, ct);
            else
                await _sender.SendVerificationEmailAsync(email, otp, ct);
        }
        catch
        {
            var created = await _db.OtpCodes
                .Where(o => o.Email == email && o.Purpose == purpose && !o.IsUsed)
                .OrderByDescending(o => o.CreatedAt).FirstOrDefaultAsync(ct);
            if (created is not null) { created.IsUsed = true; await _db.SaveChangesAsync(ct); }
            throw;
        }
        return 0;
    }

    public async Task<OtpVerifyResult> VerifyOtpAsync(string email, string code, string purpose, CancellationToken ct = default)
    {
        email = email.Trim().ToLowerInvariant();
        purpose = NormalizePurpose(purpose);
        code = code.Trim();

        var otp = await _db.OtpCodes
            .Where(o => o.Email == email && o.Purpose == purpose && !o.IsUsed)
            .OrderByDescending(o => o.CreatedAt)
            .FirstOrDefaultAsync(ct);
        if (otp is null) return new OtpVerifyResult(OtpVerifyStatus.NotFound, 0);

        if (DateTime.UtcNow > otp.ExpiresAt)
        {
            otp.IsUsed = true;
            await _db.SaveChangesAsync(ct);
            return new OtpVerifyResult(OtpVerifyStatus.Expired, 0);
        }
        if (otp.Attempts >= _opt.MaxAttempts)
        {
            otp.IsUsed = true;
            await _db.SaveChangesAsync(ct);
            return new OtpVerifyResult(OtpVerifyStatus.TooManyAttempts, 0);
        }

        var ok = CryptographicOperations.FixedTimeEquals(
            Convert.FromBase64String(otp.CodeHash),
            Convert.FromBase64String(Hash(email, purpose, code)));

        if (ok)
        {
            otp.IsUsed = true;
            await _db.SaveChangesAsync(ct);
            return new OtpVerifyResult(OtpVerifyStatus.Success, 0);
        }

        otp.Attempts++;
        var left = _opt.MaxAttempts - otp.Attempts;
        if (left <= 0) otp.IsUsed = true;
        await _db.SaveChangesAsync(ct);
        return new OtpVerifyResult(
            left <= 0 ? OtpVerifyStatus.TooManyAttempts : OtpVerifyStatus.InvalidCode,
            Math.Max(0, left));
    }

    public async Task InvalidateOtpsAsync(string email, string purpose, CancellationToken ct = default)
    {
        var list = await _db.OtpCodes
            .Where(o => o.Email == email.Trim().ToLowerInvariant()
                        && o.Purpose == NormalizePurpose(purpose) && !o.IsUsed)
            .ToListAsync(ct);
        foreach (var o in list) o.IsUsed = true;
        if (list.Count > 0) await _db.SaveChangesAsync(ct);
    }

    private string Hash(string email, string purpose, string code)
    {
        var data = Encoding.UTF8.GetBytes($"{purpose}|{email}|{code}");
        return Convert.ToBase64String(HMACSHA256.HashData(_hmacKey, data));
    }

    private static string NormalizePurpose(string purpose)
    {
        purpose = purpose.Trim().ToLowerInvariant();
        return purpose is "register" or "reset_password" ? purpose : "register";
    }
}
