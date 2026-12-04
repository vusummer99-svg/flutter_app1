using System.Security.Claims;
using HealthCareApi.Data;
using HealthCareApi.DTOs;
using HealthCareApi.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace HealthCareApi.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class OrdersController : ControllerBase
{
    private readonly AppDbContext _context;

    public OrdersController(AppDbContext context)
    {
        _context = context;
    }

    // Nhóm 5: Đặt hàng (Checkout - yêu cầu đã đăng nhập)
    [HttpPost]
    public async Task<IActionResult> CreateOrder([FromBody] CreateOrderDto dto)
    {
        var userId = GetCurrentUserId();
        if (userId == 0)
            return Unauthorized(new { message = "Vui lòng đăng nhập trước khi đặt hàng." });
        if (dto.Items == null || !dto.Items.Any())
            return BadRequest(new { message = "Đơn hàng phải chứa ít nhất 1 sản phẩm." });

        var productIds = dto.Items.Select(i => i.ProductId).ToList();
        var products = await _context.Products.Where(p => productIds.Contains(p.Id)).ToListAsync();

        decimal totalAmount = 0;
        var orderDetails = new List<OrderDetail>();

        foreach (var item in dto.Items)
        {
            var product = products.FirstOrDefault(p => p.Id == item.ProductId);
            if (product == null || !product.IsActive)
                return BadRequest(new { message = $"Sản phẩm ID {item.ProductId} không tồn tại hoặc đã ngừng bán." });

            if (product.StockQuantity < item.Quantity)
                return BadRequest(new { message = $"Sản phẩm '{product.Name}' chỉ còn {product.StockQuantity} sản phẩm trong kho." });

            var itemTotal = product.Price * item.Quantity;
            totalAmount += itemTotal;

            // Reduce stock
            product.StockQuantity -= item.Quantity;

            orderDetails.Add(new OrderDetail
            {
                ProductId = product.Id,
                ProductName = product.Name,
                ProductImage = product.ImageUrl,
                UnitPrice = product.Price,
                Quantity = item.Quantity,
                TotalPrice = itemTotal
            });
        }

        var orderCode = $"ORD-{DateTime.UtcNow:yyyyMMdd}-{Guid.NewGuid().ToString("N")[..6].ToUpper()}";

        var order = new Order
        {
            OrderCode = orderCode,
            UserId = userId,
            ReceiverName = dto.ReceiverName,
            ReceiverPhone = dto.ReceiverPhone,
            ShippingAddress = dto.ShippingAddress,
            OrderNote = dto.OrderNote,
            TotalAmount = totalAmount,
            PaymentMethod = dto.PaymentMethod,
            PaymentStatus = dto.PaymentMethod == "COD" ? "Pending" : "Pending",
            OrderStatus = "Pending",
            CreatedAt = DateTime.UtcNow,
            OrderDetails = orderDetails
        };

        _context.Orders.Add(order);

        // Clear ordered items from cart
        var cartItems = await _context.CartItems.Where(c => c.UserId == userId && productIds.Contains(c.ProductId)).ToListAsync();
        _context.CartItems.RemoveRange(cartItems);

        await _context.SaveChangesAsync();

        return CreatedAtAction(nameof(GetOrderById), new { id = order.Id }, MapToOrderDto(order));
    }

    // Nhóm 5: Hiển thị chi tiết đơn hàng
    [HttpGet("{id}")]
    [AllowAnonymous]
    public async Task<IActionResult> GetOrderById(int id)
    {
        var userId = GetCurrentUserId();
        var isAdmin = User.IsInRole("Admin");

        var order = await _context.Orders
            .Include(o => o.User)
            .Include(o => o.OrderDetails)
            .FirstOrDefaultAsync(o => o.Id == id);

        if (order == null) return NotFound(new { message = "Không tìm thấy đơn hàng." });

        if (!isAdmin && userId != 0 && order.UserId != userId)
            return Forbid();

        return Ok(MapToOrderDto(order));
    }

    // Nhóm 5: Xem danh sách & Lịch sử đơn hàng cá nhân + Tìm kiếm đơn hàng cá nhân (Nâng cao)
    [HttpGet("my-orders")]
    public async Task<IActionResult> GetMyOrders(
        [FromQuery] string? search,
        [FromQuery] string? status,
        [FromQuery] int pageIndex = 1,
        [FromQuery] int pageSize = 10)
    {
        var userId = GetCurrentUserId();
        var query = _context.Orders
            .Include(o => o.OrderDetails)
            .Where(o => o.UserId == userId)
            .AsQueryable();

        if (!string.IsNullOrWhiteSpace(search))
        {
            var s = search.ToLower().Trim();
            query = query.Where(o => o.OrderCode.ToLower().Contains(s) ||
                                     o.OrderDetails.Any(d => d.ProductName.ToLower().Contains(s)));
        }

        if (!string.IsNullOrWhiteSpace(status))
        {
            query = query.Where(o => o.OrderStatus == status);
        }

        var totalCount = await query.CountAsync();
        var items = await query
            .OrderByDescending(o => o.CreatedAt)
            .Skip((pageIndex - 1) * pageSize)
            .Take(pageSize)
            .Select(o => MapToOrderDto(o))
            .ToListAsync();

        return Ok(new PagedResult<OrderDto>
        {
            Items = items,
            PageIndex = pageIndex,
            PageSize = pageSize,
            TotalCount = totalCount
        });
    }

    // Nhóm 6: Admin - Hiển thị danh sách toàn bộ đơn hàng + Tìm kiếm & Lọc theo ngày (Nâng cao)
    [HttpGet("admin")]
    [Authorize(Roles = "Admin")]
    public async Task<IActionResult> GetAllOrders(
        [FromQuery] string? search,
        [FromQuery] string? status,
        [FromQuery] DateTime? fromDate,
        [FromQuery] DateTime? toDate,
        [FromQuery] int pageIndex = 1,
        [FromQuery] int pageSize = 10)
    {
        var query = _context.Orders
            .Include(o => o.User)
            .Include(o => o.OrderDetails)
            .AsQueryable();

        // Tìm kiếm đơn hàng (mã đơn, tên khách, số điện thoại)
        if (!string.IsNullOrWhiteSpace(search))
        {
            var s = search.ToLower().Trim();
            query = query.Where(o => o.OrderCode.ToLower().Contains(s) ||
                                     o.ReceiverName.ToLower().Contains(s) ||
                                     o.ReceiverPhone.Contains(s) ||
                                     (o.User != null && o.User.FullName.ToLower().Contains(s)));
        }

        if (!string.IsNullOrWhiteSpace(status))
        {
            query = query.Where(o => o.OrderStatus == status);
        }

        // Lọc đơn hàng theo khoảng ngày
        if (fromDate.HasValue)
        {
            var f = fromDate.Value.Date;
            query = query.Where(o => o.CreatedAt >= f);
        }

        if (toDate.HasValue)
        {
            var t = toDate.Value.Date.AddDays(1).AddTicks(-1);
            query = query.Where(o => o.CreatedAt <= t);
        }

        var totalCount = await query.CountAsync();
        var items = await query
            .OrderByDescending(o => o.CreatedAt)
            .Skip((pageIndex - 1) * pageSize)
            .Take(pageSize)
            .Select(o => MapToOrderDto(o))
            .ToListAsync();

        return Ok(new PagedResult<OrderDto>
        {
            Items = items,
            PageIndex = pageIndex,
            PageSize = pageSize,
            TotalCount = totalCount
        });
    }

    // Nhóm 6: Admin - Cập nhật trạng thái đơn hàng (Chờ xác nhận, Đang giao, Hoàn thành, Đã hủy)
    [HttpPut("admin/{id}/status")]
    [Authorize(Roles = "Admin")]
    public async Task<IActionResult> UpdateOrderStatus(int id, [FromBody] UpdateOrderStatusDto dto)
    {
        var order = await _context.Orders.FindAsync(id);
        if (order == null) return NotFound(new { message = "Không tìm thấy đơn hàng." });

        order.OrderStatus = dto.OrderStatus;
        if (!string.IsNullOrEmpty(dto.PaymentStatus))
        {
            order.PaymentStatus = dto.PaymentStatus;
        }
        else if (dto.OrderStatus == "Completed" && order.PaymentMethod == "COD")
        {
            order.PaymentStatus = "Paid";
        }

        order.UpdatedAt = DateTime.UtcNow;
        await _context.SaveChangesAsync();

        return Ok(new { message = $"Cập nhật trạng thái đơn hàng sang '{dto.OrderStatus}' thành công.", order });
    }

    private int GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return int.TryParse(sub, out var id) ? id : 0;
    }

    private static OrderDto MapToOrderDto(Order o) => new()
    {
        Id = o.Id,
        OrderCode = o.OrderCode,
        UserId = o.UserId,
        UserName = o.User?.FullName ?? o.ReceiverName,
        ReceiverName = o.ReceiverName,
        ReceiverPhone = o.ReceiverPhone,
        ShippingAddress = o.ShippingAddress,
        OrderNote = o.OrderNote,
        TotalAmount = o.TotalAmount,
        PaymentMethod = o.PaymentMethod,
        PaymentStatus = o.PaymentStatus,
        OrderStatus = o.OrderStatus,
        CreatedAt = o.CreatedAt,
        OrderDetails = o.OrderDetails.Select(d => new OrderDetailDto
        {
            Id = d.Id,
            ProductId = d.ProductId,
            ProductName = d.ProductName,
            ProductImage = d.ProductImage,
            UnitPrice = d.UnitPrice,
            Quantity = d.Quantity,
            TotalPrice = d.TotalPrice
        }).ToList()
    };
}
