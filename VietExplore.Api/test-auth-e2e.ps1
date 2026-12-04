# VietExplore.Api — Test end-to-end: đăng ký -> OTP -> quên mật khẩu -> đặt lại mật khẩu
# Chạy SAU KHI backend đã chạy: dotnet run --launch-profile http
# Cách chạy trong PowerShell, tại thư mục VietExplore.Api:
#   .\test-auth-e2e.ps1
# Script KHÔNG chứa mật khẩu / secret. Email test do bạn nhập lúc chạy.
# Mỗi bước in PASS / FAIL bằng tiếng Việt, lỗi thì dừng lại và chỉ rõ bước nào.

$base = 'http://localhost:5051/api/auth'
$script:passed = 0
$script:failed = 0

function Step($name, [scriptblock]$block) {
    Write-Host "`n== $name ==" -ForegroundColor Cyan
    try {
        & $block
        $script:passed++
        Write-Host "PASS: $name" -ForegroundColor Green
    } catch {
        $script:failed++
        Write-Host "FAIL: $name" -ForegroundColor Red
        Write-Host "  Loi: $($_.Exception.Message)" -ForegroundColor Red
        if ($_.ErrorDetails) { Write-Host "  Chi tiet: $($_.ErrorDetails.Message)" -ForegroundColor Red }
        throw
    }
}

function Post($path, $body) {
    $json = $body | ConvertTo-Json -Compress
    try {
        return Invoke-RestMethod -Method Post -Uri "$base$path" `
            -ContentType 'application/json' -Body $json -TimeoutSec 20
    } catch {
        $msg = $_.ErrorDetails.Message
        if ($msg) {
            $data = $null
            try { $data = $msg | ConvertFrom-Json } catch { $data = $null }
            if ($null -ne $data -and $null -ne $data.error) {
                throw "$($data.error): $($data.message)"
            }
            throw $msg
        }
        throw $_.Exception.Message
    }
}

function PostExpectError($path, $body, $expectedError) {
    $json = $body | ConvertTo-Json -Compress
    try {
        $null = Invoke-RestMethod -Method Post -Uri "$base$path" `
            -ContentType 'application/json' -Body $json -TimeoutSec 20
        throw "Dang le ra phai bao loi '$expectedError' nhung API lai tra thanh cong."
    } catch {
        $text = "$($_.Exception.Message) $($_.ErrorDetails.Message)"
        if ($text -notlike "*$expectedError*") { throw "Nhan loi khac du kien: $text" }
        Write-Host "  (da nhan dung loi du kien: $expectedError)" -ForegroundColor DarkGray
    }
}

# 0. Kiểm tra backend có đang chạy không
try {
    $null = Invoke-WebRequest -Uri 'http://localhost:5051/swagger/index.html' -TimeoutSec 5 -UseBasicParsing
    Write-Host "Backend dang chay o http://localhost:5051 (mo duoc Swagger)." -ForegroundColor Green
} catch {
    Write-Host "FAIL: Khong ket noi duoc http://localhost:5051." -ForegroundColor Red
    Write-Host "  Hay chay backend truoc: dotnet run --launch-profile http" -ForegroundColor Yellow
    Write-Host "  (chay trong cung cua so PowerShell da dat bien moi truong Smtp__Secret va EmailVerification__OtpHmacKey)" -ForegroundColor Yellow
    exit 1
}

$email = Read-Host "Nhap Gmail cua ban de nhan OTP test (vi du ban@gmail.com)"
if ($email -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') { Write-Host "Email khong hop le." -ForegroundColor Red; exit 1 }
$password = "MatKhau123"
$newPassword = "MatKhauMoi123"

# 1. Đăng ký — gửi OTP register
Step "1. Dang ky (POST /api/auth/register)" {
    Post '/register' @{ email = $email; password = $password; fullName = 'Test VietExplore' } | Out-Null
    Write-Host "  Da gui OTP ve Gmail $email. Kiem tra hop thu (ca Spam)."
}

# 2. Nhập sai OTP 1 lần — phải báo otp_invalid, không khoá tài khoản
Step "2. Nhap sai OTP (phai bao otp_invalid)" {
    PostExpectError '/verify-otp' @{ email = $email; code = '000000'; purpose = 'register' } 'otp_invalid'
}

# 3. Gửi lại ngay — phải báo 429 vì chưa hết 60 giây
Step "3. Gui lai OTP ngay (phai bao 429 - cho 60s)" {
    PostExpectError '/resend-otp' @{ email = $email; purpose = 'register' } 'too_many_requests'
}

# 4. Nhập đúng OTP đăng ký
$code = Read-Host "Nhap ma OTP 6 so vua nhan trong Gmail (dang ky)"
Step "4. Verify OTP dang ky (POST /api/auth/verify-otp)" {
    if ($code -notmatch '^\d{6}$') { throw "Ma OTP phai gom 6 chu so." }
    Post '/verify-otp' @{ email = $email; code = $code; purpose = 'register' } | Out-Null
}

# 5. Dùng lại mã vừa verify — phải báo otp_not_found (mã chỉ dùng 1 lần)
Step "5. Dung lai ma OTP cu (phai bao otp_not_found)" {
    PostExpectError '/verify-otp' @{ email = $email; code = $code; purpose = 'register' } 'otp_not_found'
}

# 6. Quên mật khẩu — gửi OTP reset_password
Step "6. Quen mat khau (POST /api/auth/forgot-password)" {
    Post '/forgot-password' @{ email = $email } | Out-Null
    Write-Host "  Da gui OTP dat lai mat khau ve Gmail $email."
}

$resetCode = Read-Host "Nhap ma OTP 6 so vua nhan trong Gmail (quen mat khau)"
$script:resetToken = $null
Step "7. Verify OTP quen mat khau (phai tra resetToken)" {
    if ($resetCode -notmatch '^\d{6}$') { throw "Ma OTP phai gom 6 chu so." }
    $res = Post '/verify-otp' @{ email = $email; code = $resetCode; purpose = 'reset_password' }
    $script:resetToken = $res.resetToken
    if ([string]::IsNullOrWhiteSpace($script:resetToken)) { throw "API khong tra resetToken." }
    Write-Host "  Da nhan resetToken (han 15 phut, dung 1 lan)."
}

# 8. Đặt mật khẩu mới
Step "8. Dat mat khau moi (POST /api/auth/reset-password)" {
    Post '/reset-password' @{ email = $email; resetToken = $script:resetToken; newPassword = $newPassword } | Out-Null
}

# 9. Dùng lại resetToken — phải báo invalid_reset_token
Step "9. Dung lai resetToken cu (phai bao invalid_reset_token)" {
    PostExpectError '/reset-password' @{ email = $email; resetToken = $script:resetToken; newPassword = 'MatKhauKhac123' } 'invalid_reset_token'
}

Write-Host "`n==============================" -ForegroundColor Cyan
Write-Host "KET QUA: $($script:passed) PASS, $($script:failed) FAIL" -ForegroundColor Cyan
Write-Host "Tai khoan test: $email (mat khau moi: $newPassword)" -ForegroundColor Cyan
Write-Host "Xoa tai khoan test trong SSMS neu khong can nua:" -ForegroundColor DarkGray
Write-Host "  USE VietExploreDB; DELETE FROM OtpCodes WHERE Email = '$email'; DELETE FROM Users WHERE Email = '$email';" -ForegroundColor DarkGray
