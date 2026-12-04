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
public class ProductsController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly IFileStorageService _fileStorage;

    public ProductsController(AppDbContext context, IFileStorageService fileStorage)
    {
        _context = context;
        _fileStorage = fileStorage;
    }

    // Nhóm 4: Hiển thị sản phẩm trên Trang chủ (phân trang, lọc theo danh mục, tìm kiếm từ khóa)
    [HttpGet]
    public async Task<IActionResult> GetProducts(
        [FromQuery] int? categoryId,
        [FromQuery] string? search,
        [FromQuery] string? sortBy, // "price_asc", "price_desc", "name", "newest"
        [FromQuery] int pageIndex = 1,
        [FromQuery] int pageSize = 8)
    {
        var query = _context.Products.Include(p => p.Category).Where(p => p.IsActive);

        if (categoryId.HasValue && categoryId.Value > 0)
        {
            query = query.Where(p => p.CategoryId == categoryId.Value);
        }

        if (!string.IsNullOrWhiteSpace(search))
        {
            var s = search.ToLower().Trim();
            query = query.Where(p => p.Name.ToLower().Contains(s) ||
                                     (p.Description != null && p.Description.ToLower().Contains(s)) ||
                                     (p.Manufacturer != null && p.Manufacturer.ToLower().Contains(s)));
        }

        query = sortBy switch
        {
            "price_asc" => query.OrderBy(p => p.Price),
            "price_desc" => query.OrderByDescending(p => p.Price),
            "name" => query.OrderBy(p => p.Name),
            _ => query.OrderByDescending(p => p.CreatedAt) // newest default
        };

        var totalCount = await query.CountAsync();
        var items = await query
            .Skip((pageIndex - 1) * pageSize)
            .Take(pageSize)
            .Select(p => new ProductDto
            {
                Id = p.Id,
                Name = p.Name,
                Description = p.Description,
                Price = p.Price,
                OriginalPrice = p.OriginalPrice,
                StockQuantity = p.StockQuantity,
                ImageUrl = p.ImageUrl,
                CategoryId = p.CategoryId,
                CategoryName = p.Category != null ? p.Category.Name : "",
                Manufacturer = p.Manufacturer,
                Unit = p.Unit,
                IsActive = p.IsActive,
                CreatedAt = p.CreatedAt
            })
            .ToListAsync();

        return Ok(new PagedResult<ProductDto>
        {
            Items = items,
            PageIndex = pageIndex,
            PageSize = pageSize,
            TotalCount = totalCount
        });
    }

    // Nhóm 4: Hiển thị sản phẩm mới nhất có phân trang trên trang chủ
    [HttpGet("latest")]
    public async Task<IActionResult> GetLatestProducts([FromQuery] int pageIndex = 1, [FromQuery] int pageSize = 8)
    {
        var query = _context.Products
            .Include(p => p.Category)
            .Where(p => p.IsActive)
            .OrderByDescending(p => p.CreatedAt);

        var totalCount = await query.CountAsync();
        var items = await query
            .Skip((pageIndex - 1) * pageSize)
            .Take(pageSize)
            .Select(p => new ProductDto
            {
                Id = p.Id,
                Name = p.Name,
                Description = p.Description,
                Price = p.Price,
                OriginalPrice = p.OriginalPrice,
                StockQuantity = p.StockQuantity,
                ImageUrl = p.ImageUrl,
                CategoryId = p.CategoryId,
                CategoryName = p.Category != null ? p.Category.Name : "",
                Manufacturer = p.Manufacturer,
                Unit = p.Unit,
                IsActive = p.IsActive,
                CreatedAt = p.CreatedAt
            })
            .ToListAsync();

        return Ok(new PagedResult<ProductDto>
        {
            Items = items,
            PageIndex = pageIndex,
            PageSize = pageSize,
            TotalCount = totalCount
        });
    }

    // Nhóm 4: Xem màn hình chi tiết sản phẩm
    [HttpGet("{id}")]
    public async Task<IActionResult> GetById(int id)
    {
        var p = await _context.Products
            .Include(x => x.Category)
            .FirstOrDefaultAsync(x => x.Id == id);

        if (p == null) return NotFound(new { message = "Không tìm thấy sản phẩm." });

        return Ok(MapToProductDto(p));
    }

    // Nhóm 4 Nâng cao: Hiển thị danh sách sản phẩm liên quan (cùng danh mục) có phân trang
    [HttpGet("{id}/related")]
    public async Task<IActionResult> GetRelatedProducts(int id, [FromQuery] int pageIndex = 1, [FromQuery] int pageSize = 4)
    {
        var targetProduct = await _context.Products.FindAsync(id);
        if (targetProduct == null) return NotFound(new { message = "Không tìm thấy sản phẩm." });

        var query = _context.Products
            .Include(p => p.Category)
            .Where(p => p.IsActive && p.CategoryId == targetProduct.CategoryId && p.Id != id)
            .OrderByDescending(p => p.CreatedAt);

        var totalCount = await query.CountAsync();
        var items = await query
            .Skip((pageIndex - 1) * pageSize)
            .Take(pageSize)
            .Select(p => new ProductDto
            {
                Id = p.Id,
                Name = p.Name,
                Description = p.Description,
                Price = p.Price,
                OriginalPrice = p.OriginalPrice,
                StockQuantity = p.StockQuantity,
                ImageUrl = p.ImageUrl,
                CategoryId = p.CategoryId,
                CategoryName = p.Category != null ? p.Category.Name : "",
                Manufacturer = p.Manufacturer,
                Unit = p.Unit,
                IsActive = p.IsActive,
                CreatedAt = p.CreatedAt
            })
            .ToListAsync();

        return Ok(new PagedResult<ProductDto>
        {
            Items = items,
            PageIndex = pageIndex,
            PageSize = pageSize,
            TotalCount = totalCount
        });
    }

    // Nhóm 3: Admin - Thêm sản phẩm kèm upload hình ảnh
    [Authorize(Roles = "Admin")]
    [HttpPost]
    [Consumes("multipart/form-data")]
    public async Task<IActionResult> Create([FromForm] CreateProductDto dto)
    {
        var category = await _context.Categories.FindAsync(dto.CategoryId);
        if (category == null) return BadRequest(new { message = "Danh mục sản phẩm không tồn tại." });

        string? imageUrl = null;
        if (dto.ImageFile != null && dto.ImageFile.Length > 0)
        {
            imageUrl = await _fileStorage.SaveFileAsync(dto.ImageFile, "products");
        }

        var product = new Product
        {
            Name = dto.Name,
            Description = dto.Description,
            Price = dto.Price,
            OriginalPrice = dto.OriginalPrice > 0 ? dto.OriginalPrice : dto.Price,
            StockQuantity = dto.StockQuantity,
            ImageUrl = imageUrl,
            CategoryId = dto.CategoryId,
            Manufacturer = dto.Manufacturer,
            Unit = string.IsNullOrWhiteSpace(dto.Unit) ? "Hộp" : dto.Unit,
            IsActive = true,
            CreatedAt = DateTime.UtcNow
        };

        _context.Products.Add(product);
        await _context.SaveChangesAsync();

        return CreatedAtAction(nameof(GetById), new { id = product.Id }, MapToProductDto(product, category.Name));
    }

    // Nhóm 3: Admin - Sửa sản phẩm (nếu upload ảnh mới phải tự động xóa ảnh cũ)
    [Authorize(Roles = "Admin")]
    [HttpPut("{id}")]
    [Consumes("multipart/form-data")]
    public async Task<IActionResult> Update(int id, [FromForm] UpdateProductDto dto)
    {
        var product = await _context.Products.Include(p => p.Category).FirstOrDefaultAsync(p => p.Id == id);
        if (product == null) return NotFound(new { message = "Không tìm thấy sản phẩm." });

        product.Name = dto.Name;
        product.Description = dto.Description;
        product.Price = dto.Price;
        product.OriginalPrice = dto.OriginalPrice;
        product.StockQuantity = dto.StockQuantity;
        product.CategoryId = dto.CategoryId;
        product.Manufacturer = dto.Manufacturer;
        product.Unit = dto.Unit;
        product.IsActive = dto.IsActive;
        product.UpdatedAt = DateTime.UtcNow;

        // AUTOMATIC OLD IMAGE REMOVAL ON SERVER WHEN NEW IMAGE IS UPLOADED
        if (dto.ImageFile != null && dto.ImageFile.Length > 0)
        {
            if (!string.IsNullOrEmpty(product.ImageUrl))
            {
                _fileStorage.DeleteFile(product.ImageUrl);
            }
            product.ImageUrl = await _fileStorage.SaveFileAsync(dto.ImageFile, "products");
        }

        await _context.SaveChangesAsync();
        return Ok(new { message = "Cập nhật sản phẩm thành công.", product = MapToProductDto(product) });
    }

    // Nhóm 3: Admin - Xóa sản phẩm (phải xóa tệp hình ảnh vật lý kèm theo; Nâng cao: kiểm tra ràng buộc có trong đơn hàng trước khi xóa)
    [Authorize(Roles = "Admin")]
    [HttpDelete("{id}")]
    public async Task<IActionResult> Delete(int id)
    {
        var product = await _context.Products
            .Include(p => p.OrderDetails)
            .FirstOrDefaultAsync(p => p.Id == id);

        if (product == null) return NotFound(new { message = "Không tìm thấy sản phẩm." });

        // CONSTRAINT CHECK: Kiểm tra sản phẩm đã nằm trong đơn hàng hay chưa trước khi xóa
        if (product.OrderDetails.Any())
        {
            return BadRequest(new
            {
                message = $"Không thể xóa sản phẩm '{product.Name}' vì đã tồn tại trong {product.OrderDetails.Count} đơn hàng. Bạn có thể ẩn sản phẩm thay vì xóa để bảo toàn dữ liệu lịch sử!"
            });
        }

        // PHYSICAL FILE REMOVAL ON SERVER
        if (!string.IsNullOrEmpty(product.ImageUrl))
        {
            _fileStorage.DeleteFile(product.ImageUrl);
        }

        _context.Products.Remove(product);
        await _context.SaveChangesAsync();

        return Ok(new { message = $"Đã xóa sản phẩm '{product.Name}' và tệp ảnh vật lý kèm theo thành công." });
    }

    private static ProductDto MapToProductDto(Product p, string? catName = null) => new()
    {
        Id = p.Id,
        Name = p.Name,
        Description = p.Description,
        Price = p.Price,
        OriginalPrice = p.OriginalPrice,
        StockQuantity = p.StockQuantity,
        ImageUrl = p.ImageUrl,
        CategoryId = p.CategoryId,
        CategoryName = catName ?? p.Category?.Name ?? "",
        Manufacturer = p.Manufacturer,
        Unit = p.Unit,
        IsActive = p.IsActive,
        CreatedAt = p.CreatedAt
    };
}
