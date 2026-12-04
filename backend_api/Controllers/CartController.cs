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
public class CartController : ControllerBase
{
    private readonly AppDbContext _context;

    public CartController(AppDbContext context)
    {
        _context = context;
    }

    // Nhóm 5: Xem danh sách giỏ hàng & badge số lượng
    [HttpGet]
    public async Task<IActionResult> GetCart()
    {
        var userId = GetCurrentUserId();
        var items = await _context.CartItems
            .Include(c => c.Product)
            .Where(c => c.UserId == userId)
            .Select(c => new CartItemDto
            {
                Id = c.Id,
                ProductId = c.ProductId,
                ProductName = c.Product != null ? c.Product.Name : "",
                ProductImage = c.Product != null ? c.Product.ImageUrl : null,
                UnitPrice = c.Product != null ? c.Product.Price : 0,
                Quantity = c.Quantity
            })
            .ToListAsync();

        var totalItems = items.Sum(i => i.Quantity);
        var totalPrice = items.Sum(i => i.TotalPrice);

        return Ok(new
        {
            items,
            totalItems,
            totalPrice
        });
    }

    // Nhóm 5: Thêm sản phẩm vào giỏ hàng
    [HttpPost]
    public async Task<IActionResult> AddToCart([FromBody] AddToCartDto dto)
    {
        var userId = GetCurrentUserId();
        var product = await _context.Products.FindAsync(dto.ProductId);
        if (product == null || !product.IsActive)
            return NotFound(new { message = "Sản phẩm không tồn tại hoặc đã ngừng kinh doanh." });

        var cartItem = await _context.CartItems
            .FirstOrDefaultAsync(c => c.UserId == userId && c.ProductId == dto.ProductId);

        if (cartItem != null)
        {
            cartItem.Quantity += dto.Quantity > 0 ? dto.Quantity : 1;
            cartItem.UpdatedAt = DateTime.UtcNow;
        }
        else
        {
            cartItem = new CartItem
            {
                UserId = userId,
                ProductId = dto.ProductId,
                Quantity = dto.Quantity > 0 ? dto.Quantity : 1,
                CreatedAt = DateTime.UtcNow
            };
            _context.CartItems.Add(cartItem);
        }

        await _context.SaveChangesAsync();

        var totalCount = await _context.CartItems.Where(c => c.UserId == userId).SumAsync(c => c.Quantity);
        return Ok(new { message = "Đã thêm sản phẩm vào giỏ hàng thành công.", totalCartItems = totalCount });
    }

    // Nhóm 5: Cập nhật số lượng sản phẩm trên giỏ hàng (tăng / giảm)
    [HttpPut("{productId}")]
    public async Task<IActionResult> UpdateQuantity(int productId, [FromBody] UpdateCartQuantityDto dto)
    {
        var userId = GetCurrentUserId();
        var cartItem = await _context.CartItems
            .FirstOrDefaultAsync(c => c.UserId == userId && c.ProductId == productId);

        if (cartItem == null)
        {
            if (dto.Quantity <= 0) return Ok(new { message = "Đã cập nhật số lượng thành công." });

            var product = await _context.Products.FindAsync(productId);
            if (product == null || !product.IsActive)
                return NotFound(new { message = "Sản phẩm không tồn tại hoặc đã ngừng kinh doanh." });

            cartItem = new CartItem
            {
                UserId = userId,
                ProductId = productId,
                Quantity = dto.Quantity,
                CreatedAt = DateTime.UtcNow
            };
            _context.CartItems.Add(cartItem);
        }
        else if (dto.Quantity <= 0)
        {
            _context.CartItems.Remove(cartItem);
        }
        else
        {
            cartItem.Quantity = dto.Quantity;
            cartItem.UpdatedAt = DateTime.UtcNow;
        }

        await _context.SaveChangesAsync();
        return Ok(new { message = "Đã cập nhật số lượng thành công." });
    }

    // Nhóm 5: Xóa sản phẩm khỏi giỏ hàng
    [HttpDelete("{productId}")]
    public async Task<IActionResult> RemoveItem(int productId)
    {
        var userId = GetCurrentUserId();
        var cartItem = await _context.CartItems
            .FirstOrDefaultAsync(c => c.UserId == userId && c.ProductId == productId);

        if (cartItem == null) return NotFound(new { message = "Sản phẩm không có trong giỏ hàng." });

        _context.CartItems.Remove(cartItem);
        await _context.SaveChangesAsync();

        return Ok(new { message = "Đã xóa sản phẩm khỏi giỏ hàng." });
    }

    // Xóa toàn bộ giỏ hàng
    [HttpDelete]
    public async Task<IActionResult> ClearCart()
    {
        var userId = GetCurrentUserId();
        var items = await _context.CartItems.Where(c => c.UserId == userId).ToListAsync();
        _context.CartItems.RemoveRange(items);
        await _context.SaveChangesAsync();

        return Ok(new { message = "Đã dọn sạch giỏ hàng." });
    }

    private int GetCurrentUserId()
    {
        var sub = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return int.TryParse(sub, out var id) ? id : 0;
    }
}
