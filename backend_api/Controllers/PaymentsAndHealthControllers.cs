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
public class PaymentsController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly IVietQrService _vietQrService;
    private readonly IVNPayService _vnPayService;

    public PaymentsController(AppDbContext context, IVietQrService vietQrService, IVNPayService vnPayService)
    {
        _context = context;
        _vietQrService = vietQrService;
        _vnPayService = vnPayService;
    }

    // Nhóm 5 Nâng cao: Tích hợp VietQR
    [AllowAnonymous]
    [HttpGet("vietqr/{orderId}")]
    public async Task<IActionResult> GetVietQr(int orderId)
    {
        var order = await _context.Orders.FindAsync(orderId);
        if (order == null) return NotFound(new { message = "Không tìm thấy đơn hàng." });

        var qr = _vietQrService.GenerateQr(order.OrderCode, order.TotalAmount);
        return Ok(qr);
    }

    // Nhóm 5 Nâng cao: Tích hợp VNPay
    [Authorize]
    [HttpPost("vnpay-url/{orderId}")]
    public async Task<IActionResult> CreateVNPayUrl(int orderId)
    {
        var order = await _context.Orders.FindAsync(orderId);
        if (order == null) return NotFound(new { message = "Không tìm thấy đơn hàng." });

        var ip = HttpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1";
        var url = _vnPayService.CreatePaymentUrl(order.OrderCode, order.TotalAmount, $"Thanh toan don hang {order.OrderCode}", ip);

        return Ok(new VNPayResponseDto
        {
            PaymentUrl = url,
            OrderCode = order.OrderCode,
            Amount = order.TotalAmount
        });
    }

    // Callback từ VNPay
    [HttpGet("vnpay-return")]
    public async Task<IActionResult> VNPayReturn()
    {
        var isValid = _vnPayService.ValidateSignature(Request.Query);
        var orderCode = Request.Query["vnp_TxnRef"].ToString();
        var responseCode = Request.Query["vnp_ResponseCode"].ToString();
        var transactionNo = Request.Query["vnp_TransactionNo"].ToString();

        var order = await _context.Orders.FirstOrDefaultAsync(o => o.OrderCode == orderCode);
        if (order == null) return BadRequest("Đơn hàng không tồn tại");

        if (isValid && responseCode == "00")
        {
            order.PaymentStatus = "Paid";
            order.VNPayTransactionNo = transactionNo;
            order.UpdatedAt = DateTime.UtcNow;
            await _context.SaveChangesAsync();

            return Content($"<html><body style='font-family:sans-serif;text-align:center;padding:50px;'><h2>Thanh toán thành công qua VNPay!</h2><p>Mã đơn hàng: <b>{orderCode}</b></p><p>Mã giao dịch VNPay: <b>{transactionNo}</b></p><p>Trạng thái: <b>Đã thanh toán</b></p><p>Bạn có thể quay lại ứng dụng.</p></body></html>", "text/html");
        }
        else
        {
            order.PaymentStatus = "Failed";
            order.UpdatedAt = DateTime.UtcNow;
            await _context.SaveChangesAsync();

            return Content($"<html><body style='font-family:sans-serif;text-align:center;padding:50px;color:red;'><h2>Thanh toán qua VNPay thất bại hoặc bị hủy!</h2><p>Mã lỗi: {responseCode}</p><p>Bạn có thể quay lại ứng dụng để thử lại.</p></body></html>", "text/html");
        }
    }
}

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class HealthProfileController : ControllerBase
{
    private readonly AppDbContext _context;

    public HealthProfileController(AppDbContext context)
    {
        _context = context;
    }

    [HttpGet("me")]
    public async Task<IActionResult> GetMyProfile()
    {
        var userId = GetCurrentUserId();
        var profile = await _context.HealthProfiles.FirstOrDefaultAsync(h => h.UserId == userId);
        if (profile == null)
        {
            profile = new HealthProfile
            {
                UserId = userId,
                Height = 170,
                Weight = 65,
                Bmi = 22.49m,
                UpdatedAt = DateTime.UtcNow
            };
            _context.HealthProfiles.Add(profile);
            await _context.SaveChangesAsync();
        }

        return Ok(new HealthProfileDto
        {
            Id = profile.Id,
            UserId = profile.UserId,
            Height = profile.Height,
            Weight = profile.Weight,
            Bmi = profile.Bmi,
            BloodType = profile.BloodType,
            BloodPressure = profile.BloodPressure,
            HeartRate = profile.HeartRate,
            HealthNotes = profile.HealthNotes,
            UpdatedAt = profile.UpdatedAt
        });
    }

    [HttpPut("me")]
    public async Task<IActionResult> UpdateProfile([FromBody] UpdateHealthProfileDto dto)
    {
        var userId = GetCurrentUserId();
        var profile = await _context.HealthProfiles.FirstOrDefaultAsync(h => h.UserId == userId);
        if (profile == null)
        {
            profile = new HealthProfile { UserId = userId };
            _context.HealthProfiles.Add(profile);
        }

        profile.Height = dto.Height;
        profile.Weight = dto.Weight;
        profile.BloodType = dto.BloodType;
        profile.BloodPressure = dto.BloodPressure;
        profile.HeartRate = dto.HeartRate;
        profile.HealthNotes = dto.HealthNotes;

        // Auto recalculate BMI if height and weight present
        if (dto.Height.HasValue && dto.Height.Value > 0 && dto.Weight.HasValue && dto.Weight.Value > 0)
        {
            var heightInMeters = dto.Height.Value / 100m;
            profile.Bmi = Math.Round(dto.Weight.Value / (heightInMeters * heightInMeters), 2);
        }

        profile.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync();

        return Ok(new HealthProfileDto
        {
            Id = profile.Id,
            UserId = profile.UserId,
            Height = profile.Height,
            Weight = profile.Weight,
            Bmi = profile.Bmi,
            BloodType = profile.BloodType,
            BloodPressure = profile.BloodPressure,
            HeartRate = profile.HeartRate,
            HealthNotes = profile.HealthNotes,
            UpdatedAt = profile.UpdatedAt
        });
    }

    private int GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return int.TryParse(sub, out var id) ? id : 0;
    }
}
