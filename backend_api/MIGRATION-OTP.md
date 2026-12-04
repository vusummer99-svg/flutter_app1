# Gộp OTP Gmail vào backend_api (HealthCare)

## Đã thay đổi gì

| File | Thay đổi |
|---|---|
| `Models/OtpCode.cs` (mới) | Bảng `OtpCodes`: chỉ lưu hash HMAC-SHA256 của mã 6 số, hạn 5 phút, sai 5 lần thì khoá, gửi lại cách 60 giây |
| `Models/Entities.cs` | `User` thêm `ICollection<OtpCode> OtpCodes`. Hai cột cũ `EmailVerificationCode` / `PasswordResetToken` giữ lại để tương thích dữ liệu cũ, không dùng để lưu mã OTP nữa |
| `Data/AppDbContext.cs` | Thêm `DbSet<OtpCode> OtpCodes`, cấu hình bảng + check constraint `Purpose IN ('register','reset_password')` |
| `Services/OtpServices.cs` (mới) | `GmailSmtpEmailService` (Gmail SMTP thật, thay `EmailService` giả chỉ ghi log) + `IOtpService` / `OtpService` (sinh/gửi/verify OTP, crypto RNG, hash HMAC, cooldown 60s) |
| `Services/Services.cs` | Xoá `EmailService` giả, `IEmailService` thêm `CancellationToken` (mặc định) |
| `Program.cs` | Đăng ký `SmtpOptions`, `EmailVerificationOptions`, `IEmailService -> GmailSmtpEmailService`, `IOtpService -> OtpService` |
| `appsettings.json` | Thêm mục `Smtp` và `EmailVerification` (chừa trống, điền bằng biến môi trường) |
| `Controllers/AuthController.cs` | Đăng ký không trả JWT và không trả mã OTP; đăng nhập chặn tài khoản chưa xác thực; quên mật khẩu / gửi lại / đặt lại mật khẩu dùng bảng `OtpCodes`, không trả mã trong response; thêm `POST /api/auth/resend-otp` |
| `DTOs/AllDtos.cs` | Thêm `ResendOtpDto { Email, Purpose }` |
| `otp_migration.sql` | Script tạo bảng `OtpCodes` |
| Flutter `member_repository.dart` | Không đọc mã OTP từ response nữa (`verificationCode` / `code` / `resetCode`), thêm `resendOtp(email, purpose)` |
| Flutter `register_page.dart`, `login_page.dart` | Bỏ hộp hiển thị mã OTP tự động điền, user nhập mã từ Gmail; nút gửi lại gọi `resendOtp` |

## Chạy migration (chọn 1 trong 2)

```powershell
# Cách 1: EF Core (khuyên dùng)
dotnet tool install --global dotnet-ef
dotnet ef migrations add AddOtpCodes --project backend_api
dotnet ef database update --project backend_api

# Cách 2: chạy file otp_migration.sql lên SQL Server (database HealthCareEcomDB)
sqlcmd -S DESKTOP-U4DF28H\TUANTO -d HealthCareEcomDB -i backend_api\otp_migration.sql
```

## Cấu hình Gmail (chạy trong cùng cửa sổ PowerShell trước `dotnet run`)

```powershell
$env:Smtp__Username = "email_gui_otp@gmail.com"
$env:Smtp__Secret = "mat_khau_ung_dung_gmail_16_ky_tu"
$env:EmailVerification__OtpHmacKey = "<base64 32 byte>"
# Sinh key: [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
dotnet run --project backend_api
```

Không điền secret vào `appsettings.json`, không commit `.env`.

## Kiểm tra nhanh

1. Đăng ký tài khoản mới → response 201, không có `token` / `verificationCode`, Gmail nhận mã 6 số.
2. Nhập sai mã 1 lần → báo còn 4 lần thử; sai 5 lần → mã bị khoá, phải gửi lại.
3. Gửi lại ngay → 429, chờ đủ 60 giây mới gửi được.
4. Verify đúng mã → đăng nhập được. Trước khi verify mà đăng nhập → 403.
5. Quên mật khẩu → response không có `resetCode`, mã chỉ có trong Gmail; đặt lại mật khẩu bằng mã đó, dùng lại mã cũ → lỗi.
