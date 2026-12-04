using System.Security.Claims;
using HealthCareApi.Data;
using HealthCareApi.DTOs;
using HealthCareApi.Models;
using HealthCareApi.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace HealthCareApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class AuthController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly IJwtService _jwtService;
    private readonly IEmailService _emailService;

    public AuthController(AppDbContext context, IJwtService jwtService, IEmailService emailService)
    {
        _context = context;
        _jwtService = jwtService;
        _emailService = emailService;
    }

    [HttpPost("register")]
    public async Task<IActionResult> Register([FromBody] RegisterDto dto)
    {
        if (await _context.Users.AnyAsync(u => u.Username == dto.Username))
            return BadRequest(new { message = "Tên đăng nhập đã tồn tại trên hệ thống." });

        if (await _context.Users.AnyAsync(u => u.Email == dto.Email))
            return BadRequest(new { message = "Email này đã được sử dụng." });

        var memberRole = await _context.Roles.FirstOrDefaultAsync(r => r.Name == "Member");
        if (memberRole == null)
        {
            memberRole = new Role { Name = "Member", Description = "Khách hàng" };
            _context.Roles.Add(memberRole);
            await _context.SaveChangesAsync();
        }

        var verifyCode = new Random().Next(100000, 999999).ToString();

        var user = new User
        {
            Username = dto.Username,
            Email = dto.Email,
            PasswordHash = BCrypt.Net.BCrypt.HashPassword(dto.Password),
            FullName = dto.FullName,
            PhoneNumber = dto.PhoneNumber,
            Address = dto.Address,
            RoleId = memberRole.Id,
            IsEmailVerified = false,
            EmailVerificationCode = verifyCode,
            IsActive = true,
            CreatedAt = DateTime.UtcNow
        };

        _context.Users.Add(user);
        await _context.SaveChangesAsync();

        // Extra: initialize default health profile
        _context.HealthProfiles.Add(new HealthProfile
        {
            UserId = user.Id,
            Height = 170m,
            Weight = 65m,
            Bmi = 22.49m,
            HealthNotes = "Hồ sơ sức khỏe mới tạo.",
            UpdatedAt = DateTime.UtcNow
        });
        await _context.SaveChangesAsync();

        await _emailService.SendVerificationEmailAsync(user.Email, verifyCode);

        var token = _jwtService.GenerateToken(user, memberRole.Name);

        return Ok(new AuthResponseDto
        {
            Token = token,
            Expiration = DateTime.UtcNow.AddHours(72),
            User = MapToUserDto(user, memberRole.Name),
            VerificationCode = verifyCode
        });
    }

    [HttpPost("login")]
    public async Task<IActionResult> Login([FromBody] LoginDto dto)
    {
        var user = await _context.Users
            .Include(u => u.Role)
            .FirstOrDefaultAsync(u => u.Username == dto.UsernameOrEmail || u.Email == dto.UsernameOrEmail);

        if (user == null || !BCrypt.Net.BCrypt.Verify(dto.Password, user.PasswordHash))
            return Unauthorized(new { message = "Tài khoản hoặc mật khẩu không chính xác." });

        if (!user.IsActive)
            return StatusCode(403, new { message = "Tài khoản của bạn đã bị khóa bởi Quản trị viên." });

        var roleName = user.Role?.Name ?? "Member";
        var token = _jwtService.GenerateToken(user, roleName);

        return Ok(new AuthResponseDto
        {
            Token = token,
            Expiration = DateTime.UtcNow.AddHours(72),
            User = MapToUserDto(user, roleName)
        });
    }

    [HttpPost("oauth-login")]
    public async Task<IActionResult> OAuthLogin([FromBody] OAuthLoginDto dto)
    {
        var memberRole = await _context.Roles.FirstOrDefaultAsync(r => r.Name == "Member");
        if (memberRole == null)
        {
            memberRole = new Role { Name = "Member", Description = "Khách hàng" };
            _context.Roles.Add(memberRole);
            await _context.SaveChangesAsync();
        }

        var user = await _context.Users
            .Include(u => u.Role)
            .FirstOrDefaultAsync(u => (u.OAuthProvider == dto.Provider && u.OAuthId == dto.OAuthId) || u.Email == dto.Email);

        if (user == null)
        {
            var baseUsername = dto.Email.Split('@')[0].Replace(".", "");
            var username = baseUsername;
            var counter = 1;
            while (await _context.Users.AnyAsync(u => u.Username == username))
            {
                username = $"{baseUsername}{counter++}";
            }

            user = new User
            {
                Username = username,
                Email = dto.Email,
                PasswordHash = BCrypt.Net.BCrypt.HashPassword(Guid.NewGuid().ToString("N")),
                FullName = dto.FullName,
                AvatarUrl = dto.AvatarUrl,
                OAuthProvider = dto.Provider,
                OAuthId = dto.OAuthId,
                RoleId = memberRole.Id,
                IsEmailVerified = true,
                IsActive = true,
                CreatedAt = DateTime.UtcNow
            };

            _context.Users.Add(user);
            await _context.SaveChangesAsync();

            _context.HealthProfiles.Add(new HealthProfile
            {
                UserId = user.Id,
                Height = 170m,
                Weight = 65m,
                Bmi = 22.49m,
                HealthNotes = "Tài khoản đăng nhập qua OAuth2.",
                UpdatedAt = DateTime.UtcNow
            });
            await _context.SaveChangesAsync();
        }
        else
        {
            user.OAuthProvider = dto.Provider;
            user.OAuthId = dto.OAuthId;
            if (!string.IsNullOrEmpty(dto.AvatarUrl)) user.AvatarUrl = dto.AvatarUrl;
            await _context.SaveChangesAsync();
        }

        var roleName = user.Role?.Name ?? memberRole.Name;
        var token = _jwtService.GenerateToken(user, roleName);

        return Ok(new AuthResponseDto
        {
            Token = token,
            Expiration = DateTime.UtcNow.AddHours(72),
            User = MapToUserDto(user, roleName)
        });
    }

    [Authorize]
    [HttpPost("logout")]
    public IActionResult Logout()
    {
        // Client clears JWT and local SQLite storage
        return Ok(new { message = "Đăng xuất thành công." });
    }

    [Authorize]
    [HttpPost("change-password")]
    public async Task<IActionResult> ChangePassword([FromBody] ChangePasswordDto dto)
    {
        var userId = GetCurrentUserId();
        var user = await _context.Users.FindAsync(userId);
        if (user == null) return NotFound(new { message = "Không tìm thấy người dùng." });

        if (!BCrypt.Net.BCrypt.Verify(dto.CurrentPassword, user.PasswordHash))
            return BadRequest(new { message = "Mật khẩu hiện tại không đúng." });

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(dto.NewPassword);
        await _context.SaveChangesAsync();

        return Ok(new { message = "Đổi mật khẩu thành công." });
    }

    [HttpPost("forgot-password")]
    public async Task<IActionResult> ForgotPassword([FromBody] ForgotPasswordDto dto)
    {
        var user = await _context.Users.FirstOrDefaultAsync(u => u.Email == dto.Email);
        if (user == null)
            return Ok(new { message = "Nếu email tồn tại trên hệ thống, mã khôi phục sẽ được gửi tới bạn." });

        var resetToken = new Random().Next(100000, 999999).ToString();
        user.PasswordResetToken = resetToken;
        user.PasswordResetExpires = DateTime.UtcNow.AddMinutes(15);
        await _context.SaveChangesAsync();

        await _emailService.SendPasswordResetEmailAsync(user.Email, resetToken);

        return Ok(new { message = "Mã xác thực khôi phục mật khẩu đã được gửi đến email.", resetCode = resetToken });
    }

    [HttpPost("reset-password")]
    public async Task<IActionResult> ResetPassword([FromBody] ResetPasswordDto dto)
    {
        var user = await _context.Users.FirstOrDefaultAsync(u => u.Email == dto.Email);
        if (user == null || user.PasswordResetToken != dto.Token || user.PasswordResetExpires < DateTime.UtcNow)
            return BadRequest(new { message = "Mã xác thực không hợp lệ hoặc đã hết hạn." });

        user.PasswordHash = BCrypt.Net.BCrypt.HashPassword(dto.NewPassword);
        user.PasswordResetToken = null;
        user.PasswordResetExpires = null;
        await _context.SaveChangesAsync();

        return Ok(new { message = "Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại." });
    }

    [HttpPost("send-verification-email")]
    public async Task<IActionResult> SendVerificationEmail([FromBody] ForgotPasswordDto dto)
    {
        var user = await _context.Users.FirstOrDefaultAsync(u => u.Email == dto.Email);
        if (user == null)
            return NotFound(new { message = "Không tìm thấy người dùng với email này." });

        var verifyCode = new Random().Next(100000, 999999).ToString();
        user.EmailVerificationCode = verifyCode;
        await _context.SaveChangesAsync();

        await _emailService.SendVerificationEmailAsync(user.Email, verifyCode);

        return Ok(new { message = "Mã xác thực email đã được tạo và gửi thành công.", code = verifyCode });
    }

    [HttpPost("verify-email")]
    public async Task<IActionResult> VerifyEmail([FromBody] VerifyEmailDto dto)
    {
        var user = await _context.Users.FirstOrDefaultAsync(u => u.Email == dto.Email);
        if (user == null || user.EmailVerificationCode != dto.Code)
            return BadRequest(new { message = "Mã xác nhận email không chính xác." });

        user.IsEmailVerified = true;
        user.EmailVerificationCode = null;
        await _context.SaveChangesAsync();

        return Ok(new { message = "Xác thực email thành công." });
    }

    [Authorize]
    [HttpGet("me")]
    public async Task<IActionResult> GetProfile()
    {
        var userId = GetCurrentUserId();
        var user = await _context.Users.Include(u => u.Role).FirstOrDefaultAsync(u => u.Id == userId);
        if (user == null) return NotFound(new { message = "Không tìm thấy người dùng." });

        return Ok(MapToUserDto(user, user.Role?.Name ?? "Member"));
    }

    [Authorize]
    [HttpPut("profile")]
    public async Task<IActionResult> UpdateProfile([FromBody] UpdateProfileDto dto)
    {
        var userId = GetCurrentUserId();
        var user = await _context.Users.Include(u => u.Role).FirstOrDefaultAsync(u => u.Id == userId);
        if (user == null) return NotFound(new { message = "Không tìm thấy người dùng." });

        user.FullName = dto.FullName;
        user.PhoneNumber = dto.PhoneNumber;
        user.Address = dto.Address;
        if (!string.IsNullOrEmpty(dto.AvatarUrl)) user.AvatarUrl = dto.AvatarUrl;

        await _context.SaveChangesAsync();
        return Ok(MapToUserDto(user, user.Role?.Name ?? "Member"));
    }

    private int GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return int.TryParse(sub, out var id) ? id : 0;
    }

    private static UserDto MapToUserDto(User user, string roleName) => new()
    {
        Id = user.Id,
        Username = user.Username,
        Email = user.Email,
        FullName = user.FullName,
        PhoneNumber = user.PhoneNumber,
        Address = user.Address,
        AvatarUrl = user.AvatarUrl,
        RoleName = roleName,
        RoleId = user.RoleId,
        IsEmailVerified = user.IsEmailVerified,
        IsActive = user.IsActive,
        CreatedAt = user.CreatedAt
    };
}
