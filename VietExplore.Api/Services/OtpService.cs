// VietExplore.Api — OTP lưu DB (bảng OtpCodes)
// File: Services/OtpService.cs

using System.Security.Cryptography;
using System.Text;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using VietExplore.Api.Data;
using VietExplore.Api.Models;

namespace VietExplore.Api.Services;

public sealed class EmailVerificationOptions
{
    public string OtpHmacKey { get; set; } = string.Empty; // base64 32 byte, qua env
    public int OtpExpiryMinutes { get; set; } = 5;
    public int MaxAttempts { get; set; } = 5;
    public int ResendCooldownSeconds { get; set; } = 60;
    public int ResetTokenExpiryMinutes { get; set; } = 15;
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
    private readonly IEmailSender _sender;
    private readonly EmailVerificationOptions _opt;
    private readonly byte[] _hmacKey;

    public OtpService(AppDbContext db, IEmailSender sender, IOptions<EmailVerificationOptions> opt)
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
            latest.IsUsed = true; // vô hiệu mã cũ trước khi tạo mã mới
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

        try { await _sender.SendOtpAsync(email, otp, purpose, ct); }
        catch
        {
            // Gửi mail lỗi thì vô hiệu mã vừa tạo để user gửi lại được.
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
