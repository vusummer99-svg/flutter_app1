using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using HealthCareApi.DTOs;
using HealthCareApi.Models;
using Microsoft.IdentityModel.Tokens;

namespace HealthCareApi.Services;

// 1. File Storage Service
public interface IFileStorageService
{
    Task<string> SaveFileAsync(IFormFile file, string subFolder);
    void DeleteFile(string? relativeOrAbsoluteUrl);
}

public class FileStorageService : IFileStorageService
{
    private readonly IWebHostEnvironment _env;
    private readonly IHttpContextAccessor _httpContextAccessor;

    public FileStorageService(IWebHostEnvironment env, IHttpContextAccessor httpContextAccessor)
    {
        _env = env;
        _httpContextAccessor = httpContextAccessor;
    }

    public async Task<string> SaveFileAsync(IFormFile file, string subFolder)
    {
        if (file == null || file.Length == 0)
            return string.Empty;

        var webRoot = _env.WebRootPath ?? Path.Combine(_env.ContentRootPath, "wwwroot");
        var targetDir = Path.Combine(webRoot, "uploads", subFolder);

        if (!Directory.Exists(targetDir))
            Directory.CreateDirectory(targetDir);

        var extension = Path.GetExtension(file.FileName);
        var fileName = $"{Guid.NewGuid():N}{extension}";
        var fullPath = Path.Combine(targetDir, fileName);

        using (var stream = new FileStream(fullPath, FileMode.Create))
        {
            await file.CopyToAsync(stream);
        }

        var req = _httpContextAccessor.HttpContext?.Request;
        var baseUrl = req != null ? $"{req.Scheme}://{req.Host}" : "";
        return $"{baseUrl}/uploads/{subFolder}/{fileName}";
    }

    public void DeleteFile(string? fileUrl)
    {
        if (string.IsNullOrWhiteSpace(fileUrl)) return;

        try
        {
            // If it's a URL, extract /uploads/...
            var uri = new Uri(fileUrl, UriKind.RelativeOrAbsolute);
            string relativePath;
            if (uri.IsAbsoluteUri)
            {
                relativePath = uri.AbsolutePath.TrimStart('/');
            }
            else
            {
                relativePath = fileUrl.TrimStart('/');
            }

            if (!relativePath.StartsWith("uploads"))
                return; // Don't delete external URLs like unsplash

            var webRoot = _env.WebRootPath ?? Path.Combine(_env.ContentRootPath, "wwwroot");
            var fullPath = Path.Combine(webRoot, relativePath.Replace('/', Path.DirectorySeparatorChar));

            if (File.Exists(fullPath))
            {
                File.Delete(fullPath);
            }
        }
        catch
        {
            // Ignore errors if file doesn't exist or is external
        }
    }
}

// 2. JWT Service
public interface IJwtService
{
    string GenerateToken(User user, string roleName);
}

public class JwtService : IJwtService
{
    private readonly IConfiguration _config;

    public JwtService(IConfiguration config)
    {
        _config = config;
    }

    public string GenerateToken(User user, string roleName)
    {
        var secretKey = _config["Jwt:Key"] ?? "HealthCareSecretKeySuperLong2026StrongSecurityKeyHere!";
        var issuer = _config["Jwt:Issuer"] ?? "HealthCareApi";
        var audience = _config["Jwt:Audience"] ?? "HealthCareMobileApp";
        var expiryHours = int.TryParse(_config["Jwt:ExpiryHours"], out var h) ? h : 72;

        var claims = new List<Claim>
        {
            new(ClaimTypes.NameIdentifier, user.Id.ToString()),
            new(ClaimTypes.Name, user.Username),
            new(ClaimTypes.Email, user.Email),
            new(ClaimTypes.Role, roleName),
            new("FullName", user.FullName)
        };

        var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secretKey));
        var creds = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);

        var token = new JwtSecurityToken(
            issuer: issuer,
            audience: audience,
            claims: claims,
            expires: DateTime.UtcNow.AddHours(expiryHours),
            signingCredentials: creds
        );

        return new JwtSecurityTokenHandler().WriteToken(token);
    }
}

// 3. Email Service
public interface IEmailService
{
    Task SendVerificationEmailAsync(string toEmail, string code);
    Task SendPasswordResetEmailAsync(string toEmail, string token);
}

public class EmailService : IEmailService
{
    private readonly ILogger<EmailService> _logger;

    public EmailService(ILogger<EmailService> logger)
    {
        _logger = logger;
    }

    public Task SendVerificationEmailAsync(string toEmail, string code)
    {
        _logger.LogInformation("[EMAIL SERVICE] To: {Email} | Verification Code: {Code}", toEmail, code);
        return Task.CompletedTask;
    }

    public Task SendPasswordResetEmailAsync(string toEmail, string token)
    {
        _logger.LogInformation("[EMAIL SERVICE] To: {Email} | Password Reset Token: {Token}", toEmail, token);
        return Task.CompletedTask;
    }
}

// 4. VietQR Service
public interface IVietQrService
{
    VietQrResponseDto GenerateQr(string orderCode, decimal amount);
}

public class VietQrService : IVietQrService
{
    private readonly IConfiguration _config;

    public VietQrService(IConfiguration config)
    {
        _config = config;
    }

    public VietQrResponseDto GenerateQr(string orderCode, decimal amount)
    {
        var bankId = _config["VietQR:BankId"] ?? "MB"; // MBBank
        var accountNo = _config["VietQR:AccountNo"] ?? "0987654321";
        var accountName = _config["VietQR:AccountName"] ?? "HEALTHCARE ECOM";
        var description = $"THANHTOAN {orderCode}";

        // VietQR standard quicklink format:
        // https://img.vietqr.io/image/<BANK_ID>-<ACCOUNT_NO>-compact2.png?amount=<AMOUNT>&addInfo=<DESCRIPTION>&accountName=<ACCOUNT_NAME>
        var qrUrl = $"https://img.vietqr.io/image/{bankId}-{accountNo}-compact2.png?amount={(long)amount}&addInfo={Uri.EscapeDataString(description)}&accountName={Uri.EscapeDataString(accountName)}";

        return new VietQrResponseDto
        {
            QrImageUrl = qrUrl,
            BankId = bankId,
            AccountNo = accountNo,
            AccountName = accountName,
            Amount = amount,
            Description = description
        };
    }
}

// 5. VNPay Service
public interface IVNPayService
{
    string CreatePaymentUrl(string orderCode, decimal amount, string orderInfo, string ipAddress);
    bool ValidateSignature(IQueryCollection query);
}

public class VNPayService : IVNPayService
{
    private readonly IConfiguration _config;

    public VNPayService(IConfiguration config)
    {
        _config = config;
    }

    public string CreatePaymentUrl(string orderCode, decimal amount, string orderInfo, string ipAddress)
    {
        var vnp_TmnCode = _config["VNPay:TmnCode"] ?? "CGXZPL01";
        var vnp_HashSecret = _config["VNPay:HashSecret"] ?? "XNBCJFAKAZQSGTARRLKHYOZVHNYVZVYA";
        var vnp_Url = _config["VNPay:BaseUrl"] ?? "https://sandbox.vnpayment.vn/paymentv2/vpcpay.html";
        var vnp_ReturnUrl = _config["VNPay:ReturnUrl"] ?? "http://localhost:5000/api/payments/vnpay-return";

        var vnp_Params = new SortedDictionary<string, string>
        {
            { "vnp_Version", "2.1.0" },
            { "vnp_Command", "pay" },
            { "vnp_TmnCode", vnp_TmnCode },
            { "vnp_Amount", ((long)(amount * 100)).ToString() }, // VNPay amount is in VND x 100
            { "vnp_CreateDate", DateTime.Now.ToString("yyyyMMddHHmmss") },
            { "vnp_CurrCode", "VND" },
            { "vnp_IpAddr", string.IsNullOrWhiteSpace(ipAddress) ? "127.0.0.1" : ipAddress },
            { "vnp_Locale", "vn" },
            { "vnp_OrderInfo", orderInfo },
            { "vnp_OrderType", "other" },
            { "vnp_ReturnUrl", vnp_ReturnUrl },
            { "vnp_TxnRef", orderCode }
        };

        var queryData = new StringBuilder();
        var rawData = new StringBuilder();

        foreach (var kv in vnp_Params)
        {
            if (!string.IsNullOrEmpty(kv.Value))
            {
                queryData.Append(WebUtility.UrlEncode(kv.Key) + "=" + WebUtility.UrlEncode(kv.Value) + "&");
                rawData.Append(WebUtility.UrlEncode(kv.Key) + "=" + WebUtility.UrlEncode(kv.Value) + "&");
            }
        }

        var queryString = queryData.ToString().TrimEnd('&');
        var rawHash = rawData.ToString().TrimEnd('&');
        var secureHash = HmacSha512(vnp_HashSecret, rawHash);

        return $"{vnp_Url}?{queryString}&vnp_SecureHash={secureHash}";
    }

    public bool ValidateSignature(IQueryCollection query)
    {
        var vnp_HashSecret = _config["VNPay:HashSecret"] ?? "XNBCJFAKAZQSGTARRLKHYOZVHNYVZVYA";
        var vnp_SecureHash = query["vnp_SecureHash"].ToString();

        var sortedParams = new SortedDictionary<string, string>();
        foreach (var item in query)
        {
            if (!string.IsNullOrEmpty(item.Key) && item.Key.StartsWith("vnp_") && item.Key != "vnp_SecureHash" && item.Key != "vnp_SecureHashType")
            {
                sortedParams.Add(item.Key, item.Value.ToString());
            }
        }

        var rawData = new StringBuilder();
        foreach (var kv in sortedParams)
        {
            if (!string.IsNullOrEmpty(kv.Value))
            {
                rawData.Append(WebUtility.UrlEncode(kv.Key) + "=" + WebUtility.UrlEncode(kv.Value) + "&");
            }
        }

        var checkHash = HmacSha512(vnp_HashSecret, rawData.ToString().TrimEnd('&'));
        return checkHash.Equals(vnp_SecureHash, StringComparison.OrdinalIgnoreCase);
    }

    private static string HmacSha512(string key, string input)
    {
        using var hmac = new HMACSHA512(Encoding.UTF8.GetBytes(key));
        var hash = hmac.ComputeHash(Encoding.UTF8.GetBytes(input));
        return BitConverter.ToString(hash).Replace("-", "").ToLower();
    }
}
