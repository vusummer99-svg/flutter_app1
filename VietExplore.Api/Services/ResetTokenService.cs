// VietExplore.Api — Reset token không cần thêm bảng.
// File: Services/ResetTokenService.cs
// Token = base64url(payload + chữ ký HMAC). Payload gồm email, hạn dùng, SecurityStamp.
// Đổi mật khẩu xong SecurityStamp đổi -> token cũ tự hết hiệu lực (đăng xuất phiên cũ).

using System.Security.Cryptography;
using System.Text;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using VietExplore.Api.Data;
using VietExplore.Api.Models;

namespace VietExplore.Api.Services;

public interface IResetTokenService
{
    string CreateToken(User user);
    Task<User?> ValidateTokenAsync(string email, string token, CancellationToken ct = default);
}

public sealed class ResetTokenService : IResetTokenService
{
    private readonly AppDbContext _db;
    private readonly byte[] _key;
    private readonly int _expiryMinutes;

    public ResetTokenService(AppDbContext db, IOptions<EmailVerificationOptions> opt)
    {
        _db = db;
        var o = opt.Value;
        _expiryMinutes = o.ResetTokenExpiryMinutes;
        if (string.IsNullOrWhiteSpace(o.OtpHmacKey))
            throw new InvalidOperationException("Chưa cấu hình EmailVerification__OtpHmacKey.");
        _key = Convert.FromBase64String(o.OtpHmacKey);
    }

    public string CreateToken(User user)
    {
        var expiry = DateTimeOffset.UtcNow.AddMinutes(_expiryMinutes).ToUnixTimeSeconds();
        var payload = $"{user.Email}|{expiry}|{user.SecurityStamp}";
        var sig = Convert.ToBase64String(HMACSHA256.HashData(_key, Encoding.UTF8.GetBytes(payload)));
        var raw = $"{payload}|{sig}";
        return Convert.ToBase64String(Encoding.UTF8.GetBytes(raw))
            .Replace("+", "-").Replace("/", "_").TrimEnd('=');
    }

    public async Task<User?> ValidateTokenAsync(string email, string token, CancellationToken ct = default)
    {
        string raw;
        try
        {
            var padded = token.Replace("-", "+").Replace("_", "/");
            padded += new string('=', (4 - padded.Length % 4) % 4);
            raw = Encoding.UTF8.GetString(Convert.FromBase64String(padded));
        }
        catch { return null; }

        var parts = raw.Split('|');
        if (parts.Length != 4) return null;
        var (tokenEmail, expiryStr, stampStr, sig) = (parts[0], parts[1], parts[2], parts[3]);
        if (!string.Equals(tokenEmail, email.Trim().ToLowerInvariant(), StringComparison.OrdinalIgnoreCase))
            return null;
        if (!long.TryParse(expiryStr, out var expiry) || DateTimeOffset.UtcNow.ToUnixTimeSeconds() > expiry)
            return null;

        var payload = $"{tokenEmail}|{expiryStr}|{stampStr}";
        var expected = Convert.ToBase64String(HMACSHA256.HashData(_key, Encoding.UTF8.GetBytes(payload)));
        if (!CryptographicOperations.FixedTimeEquals(
                Encoding.UTF8.GetBytes(sig), Encoding.UTF8.GetBytes(expected)))
            return null;

        var user = await _db.Users.FirstOrDefaultAsync(u => u.Email == tokenEmail, ct);
        if (user is null || user.SecurityStamp.ToString() != stampStr) return null;
        return user;
    }
}
