# VietExplore.Api — Tạo Migration và sinh bảng Users + OtpCodes trên SQL Server
# Chạy trong PowerShell, tại thư mục chứa file VietExplore.Api.csproj này.
# Yêu cầu: .NET 9 SDK đã cài, SQL Server đang chạy và connection string đúng.

# 1. Cài tool EF Core CLI (chỉ cần 1 lần trên máy)
dotnet tool install --global dotnet-ef
# Nếu đã cài rồi mà báo lỗi, chạy: dotnet tool update --global dotnet-ef

# 2. Khôi phục package
dotnet restore

# 3. Tạo migration đầu tiên (sinh file trong thư mục Migrations/)
dotnet ef migrations add InitialCreate

# 4. Áp migration vào SQL Server — tự tạo database VietExploreDB (nếu chưa có)
#    và 2 bảng Users, OtpCodes
dotnet ef database update

Write-Host "Xong. Kiem tra bang SSMS: USE VietExploreDB; SELECT * FROM Users; SELECT * FROM OtpCodes;" -ForegroundColor Green

# --- Các lệnh hữu ích khác ---
# Xem migration đã áp:        dotnet ef migrations list
# Xoá migration cuối (chưa áp): dotnet ef migrations remove
# Sinh file SQL thay vì áp trực tiếp: dotnet ef migrations script -o migration.sql
# Huỷ database (cẩn thận):     dotnet ef database drop
