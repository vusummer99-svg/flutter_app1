// VietExplore.Api — Gửi OTP qua Gmail SMTP
// File: Services/EmailService.cs
// Gmail: smtp.gmail.com:587 + STARTTLS. Đăng nhập bằng Gmail + mật khẩu ứng dụng 16 ký tự
// (tài khoản phải bật 2-Step Verification). Secret chỉ qua biến môi trường Smtp__Secret.

using System.Net;
using System.Net.Mail;
using Microsoft.Extensions.Options;

namespace VietExplore.Api.Services;

public sealed class SmtpOptions
{
    public string Host { get; set; } = "smtp.gmail.com";
    public int Port { get; set; } = 587;
    public string Username { get; set; } = string.Empty;
    public string Sender { get; set; } = string.Empty;
    public string Secret { get; set; } = string.Empty; // chỉ qua env, không hardcode
}

public interface IEmailSender
{
    Task SendOtpAsync(string toEmail, string otp, string purpose, CancellationToken ct = default);
}

public sealed class GmailSmtpEmailSender : IEmailSender
{
    private readonly SmtpOptions _opt;
    public GmailSmtpEmailSender(IOptions<SmtpOptions> opt) => _opt = opt.Value;

    public async Task SendOtpAsync(string toEmail, string otp, string purpose, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(_opt.Username) || string.IsNullOrWhiteSpace(_opt.Secret))
            throw new InvalidOperationException(
                "Chưa cấu hình Gmail. Đặt biến môi trường Smtp__Username và Smtp__Secret (mật khẩu ứng dụng Gmail).");

        var password = _opt.Secret.Replace(" ", "").Trim();
        var sender = string.IsNullOrWhiteSpace(_opt.Sender) ? _opt.Username : _opt.Sender;
        var isReset = purpose == "reset_password";
        var action = isReset ? "đặt lại mật khẩu" : "đăng ký tài khoản";

        using var message = new MailMessage
        {
            From = new MailAddress(sender, "VietExplore"),
            Subject = $"[VietExplore] Mã OTP {action}: {otp}",
            Body = BuildHtml(otp, action),
            IsBodyHtml = true,
        };
        message.To.Add(toEmail);

        using var client = new SmtpClient(_opt.Host, _opt.Port)
        {
            EnableSsl = true,
            Credentials = new NetworkCredential(_opt.Username, password),
            Timeout = 15_000,
        };
        await client.SendMailAsync(message, ct);
    }

    private static string BuildHtml(string otp, string action) => $$"""
        <!DOCTYPE html>
        <html lang="vi"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Mã OTP VietExplore</title></head>
        <body style="margin:0;padding:0;background:#f2f4f7;font-family:Arial,Helvetica,sans-serif;">
        <div style="max-width:480px;margin:0 auto;padding:24px 16px;">
          <div style="background:#ffffff;border-radius:12px;padding:28px 24px;text-align:center;">
            <div style="font-size:22px;font-weight:700;color:#0f766e;">VietExplore</div>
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
