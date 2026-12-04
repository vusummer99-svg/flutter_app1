# VietExplore.Api — Backend tạo mới hoàn toàn từ đầu

Đăng ký + Quên mật khẩu với OTP 6 số gửi về Gmail. Chỉ có 2 bảng: `Users` và `OtpCodes`.

- **Project:** `VietExplore.Api` — ASP.NET Core Web API (.NET 9)
- **DbContext:** `AppDbContext` (`Data/AppDbContext.cs`)
- **Database:** **SQL Server** — `VietExploreDB` trên máy bạn
- **Gửi mail:** Gmail SMTP (`smtp.gmail.com:587`, STARTTLS), mật khẩu ứng dụng
- **Frontend:** Flutter, API ở `http://localhost:5051`, Swagger ở `http://localhost:5051/swagger`

## 1. Cấu trúc

```
VietExplore.Api/
├── VietExplore.Api.csproj          # net9.0, EF Core SqlServer, BCrypt, Swagger
├── Program.cs                      # cấu hình đầy đủ
├── appsettings.json                # CHỖ ĐIỀN connection string + Gmail (Secret để trống)
├── appsettings.Development.json
├── Properties/launchSettings.json  # http://localhost:5051
├── .env.example                    # chỗ dán key, không commit file .env thật
├── .gitignore
├── run-migration.ps1               # lệnh migration
├── test-auth-e2e.ps1               # test end-to-end 9 bước, chạy sau khi backend đã chạy
├── Models/
│   ├── User.cs                     # bảng Users
│   └── OtpCode.cs                  # bảng OtpCodes (chỉ lưu hash HMAC, không lưu mã gốc)
├── Data/
│   └── AppDbContext.cs             # DbSet<User>, DbSet<OtpCode>, index + check constraint
├── Services/
│   ├── EmailService.cs             # Gmail SMTP + template HTML mobile
│   ├── OtpService.cs               # sinh / gửi / verify / khoá OTP (5 phút, sai 5 lần, chờ 60s)
│   └── ResetTokenService.cs        # reset token ký HMAC, hạn 15 phút, không cần thêm bảng
└── Controllers/
    └── AuthController.cs           # register / verify-otp / resend-otp / forgot-password / reset-password
```

## 2. Chạy migration — tự sinh 2 bảng trên SQL Server

Chạy file `run-migration.ps1`, hoặc gõ tay từng lệnh trong PowerShell tại thư mục này:

```powershell
# Cài tool EF (1 lần trên máy)
dotnet tool install --global dotnet-ef

dotnet restore

# Tạo migration đầu tiên
dotnet ef migrations add InitialCreate

# Áp vào SQL Server — tự tạo DB VietExploreDB + bảng Users, OtpCodes
dotnet ef database update

# Kiểm tra trong SSMS:
#   USE VietExploreDB; SELECT * FROM Users; SELECT * FROM OtpCodes;
```

Các lệnh khác: `dotnet ef migrations list`, `dotnet ef migrations script -o migration.sql` (xuất file SQL thay vì áp trực tiếp), `dotnet ef migrations remove` (xoá migration cuối chưa áp).

Nếu SQL Server chưa chạy, hoặc connection string sai, `database update` sẽ báo lỗi kết nối — kiểm tra lại `Server=DESKTOP-U4DF28H\TUANTO` và SQL Server đã bật chưa.

## 3. Điền key — biến môi trường (PowerShell, cùng cửa sổ sẽ chạy backend)

```powershell
# SQL Server — hoặc sửa trực tiếp trong appsettings.json
$env:ConnectionStrings__DefaultConnection = 'Server=DESKTOP-U4DF28H\TUANTO;Database=VietExploreDB;Integrated Security=True;Encrypt=True;TrustServerCertificate=True;Connect Timeout=5'

# Gmail SMTP
$env:Smtp__Host     = 'smtp.gmail.com'
$env:Smtp__Port     = '587'
$env:Smtp__Username = 'email_gui_otp@gmail.com'
$env:Smtp__Sender   = $env:Smtp__Username
# Mật khẩu ứng dụng Gmail 16 ký tự — dán vào đây, không ghi vào appsettings.json / Git.
$env:Smtp__Secret   = 'MAT_KHAU_UNG_DUNG_16_KY_TU'

# Khóa HMAC 32 byte, sinh 1 lần và giữ cố định
$bytes = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
$env:EmailVerification__OtpHmacKey = [Convert]::ToBase64String($bytes)
```

Điều kiện Gmail: tài khoản gửi đã bật 2-Step Verification, app password tạo ở Google Account → Security → App passwords → Mail.

## 4. Chạy backend

```powershell
dotnet run --launch-profile http
# Mở http://localhost:5051/swagger để test 5 endpoint.
```

## 5. Endpoint

| Endpoint | Body | Kết quả |
|---|---|---|
| `POST /api/auth/register` | `{email, password, fullName}` | 201 + gửi OTP `register`. Email đã verify → 409. |
| `POST /api/auth/verify-otp` | `{email, code, purpose}` | `register` → kích hoạt `is_verified=true`. `reset_password` → trả `{resetToken, expiresInMinutes: 15}`. |
| `POST /api/auth/resend-otp` | `{email, purpose}` | Gửi mã mới. Trong 60s → 429 + `retryAfterSeconds`. |
| `POST /api/auth/forgot-password` | `{email}` | Luôn trả cùng message, chỉ gửi mail khi user tồn tại + đã verify. |
| `POST /api/auth/reset-password` | `{email, resetToken, newPassword}` | Hash BCrypt, đổi `SecurityStamp` (phiên cũ hết hiệu lực), xoá OTP. |

Lỗi đều dạng `{ "error": "otp_expired", "message": "..." }` bằng tiếng Việt: `invalid_input`, `email_exists`, `otp_not_found`, `otp_invalid`, `otp_expired`, `otp_locked`, `too_many_requests`, `user_not_found`, `already_verified`, `invalid_reset_token`.

## 6. Test nhanh

Cách nhanh nhất — chạy script test end-to-end (9 bước, tự kiểm tra PASS/FAIL):

```powershell
.\test-auth-e2e.ps1
```

Script sẽ đi hết luồng: đăng ký → nhập sai OTP (phải báo `otp_invalid`) → gửi lại ngay (phải báo 429) → nhập đúng OTP đăng ký → dùng lại mã cũ (phải báo `otp_not_found`) → quên mật khẩu → verify OTP reset → đặt mật khẩu mới → dùng lại reset token (phải báo `invalid_reset_token`). Bạn chỉ cần nhập email test và 2 mã OTP lấy trong Gmail lúc script hỏi.

Test tay bằng curl / PowerShell nếu muốn kiểm tra từng endpoint riêng:

```powershell
$base = 'http://localhost:5051/api/auth'
Invoke-RestMethod -Method Post -Uri "$base/register" -ContentType 'application/json' `
  -Body '{"email":"ban@gmail.com","password":"MatKhau123","fullName":"Nguyen Van A"}'
# Lấy mã 6 số trong Gmail rồi verify:
Invoke-RestMethod -Method Post -Uri "$base/verify-otp" -ContentType 'application/json' `
  -Body '{"email":"ban@gmail.com","code":"123456","purpose":"register"}'
```

Test thêm: gửi lại trong 60s phải nhận 429; nhập sai 5 lần phải nhận `otp_locked`; dùng lại mã đã verify phải nhận `otp_not_found`.

## 7. Đổi tên project / DbContext nếu muốn

- Đổi tên project: đổi tên thư mục + file `.csproj`, sửa `RootNamespace` trong `.csproj` và namespace `VietExplore.Api.*` trong các file.
- Đổi tên DbContext: đổi tên class `AppDbContext` trong `Data/AppDbContext.cs` và 3 chỗ dùng nó trong `Program.cs`, `Services/OtpService.cs`, `Services/ResetTokenService.cs`, `Controllers/AuthController.cs`.
- Đổi database khác (MySQL / PostgreSQL): đổi package `Microsoft.EntityFrameworkCore.SqlServer` thành `Pomelo.EntityFrameworkCore.MySql` / `Npgsql.EntityFrameworkCore.PostgreSQL`, đổi `UseSqlServer` thành `UseMySql` / `UseNpgsql` trong `Program.cs`, rồi chạy lại migration. Cấu hình SQL trong `AppDbContext` dùng `SYSUTCDATETIME()` là hàm của SQL Server nên cần sửa thành hàm tương đương của DB đó.
