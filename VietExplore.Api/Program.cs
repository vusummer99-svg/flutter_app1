// VietExplore.Api — Program.cs hoàn chỉnh, tạo mới từ đầu.
// Chạy: dotnet run --launch-profile http   (http://localhost:5051, xem Properties/launchSettings.json)

using Microsoft.EntityFrameworkCore;
using VietExplore.Api.Data;
using VietExplore.Api.Services;

var builder = WebApplication.CreateBuilder(args);

// 1. Database — SQL Server. Connection string lấy từ appsettings.json
//    hoặc biến môi trường ConnectionStrings__DefaultConnection (ưu tiên env).
builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));

// 2. Gmail SMTP + OTP — đọc từ appsettings.json, secret chỉ qua biến môi trường.
//    Xem appsettings.json và .env.example để biết chỗ điền.
builder.Services.Configure<SmtpOptions>(builder.Configuration.GetSection("Smtp"));
builder.Services.Configure<EmailVerificationOptions>(builder.Configuration.GetSection("EmailVerification"));
builder.Services.AddSingleton<IEmailSender, GmailSmtpEmailSender>();
builder.Services.AddScoped<IOtpService, OtpService>();
builder.Services.AddScoped<IResetTokenService, ResetTokenService>();

// 3. API + Swagger (để test nhanh ở /swagger)
builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// 4. CORS — cho Flutter web chạy ở localhost:5173 gọi API.
//    Khi deploy thật thì thay AllowAnyOrigin bằng WithOrigins("https://domain-cua-ban").
builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowFlutter", policy => policy
        .AllowAnyOrigin()
        .AllowAnyMethod()
        .AllowAnyHeader());
});

var app = builder.Build();

app.UseSwagger();
app.UseSwaggerUI();

app.UseCors("AllowFlutter");
app.UseAuthorization();
app.MapControllers();

app.Run();
