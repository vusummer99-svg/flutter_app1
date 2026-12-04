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
public class CategoriesController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly IFileStorageService _fileStorage;

    public CategoriesController(AppDbContext context, IFileStorageService fileStorage)
    {
        _context = context;
        _fileStorage = fileStorage;
    }

    [HttpGet]
    public async Task<IActionResult> GetAll()
    {
        var categories = await _context.Categories
            .Include(c => c.Products)
            .OrderBy(c => c.DisplayOrder)
            .ThenBy(c => c.Name)
            .Select(c => new CategoryDto
            {
                Id = c.Id,
                Name = c.Name,
                Description = c.Description,
                ImageUrl = c.ImageUrl,
                DisplayOrder = c.DisplayOrder,
                IsActive = c.IsActive,
                ProductCount = c.Products.Count(p => p.IsActive),
                CreatedAt = c.CreatedAt
            })
            .ToListAsync();

        return Ok(categories);
    }

    [HttpGet("{id}")]
    public async Task<IActionResult> GetById(int id)
    {
        var c = await _context.Categories
            .Include(x => x.Products)
            .FirstOrDefaultAsync(x => x.Id == id);

        if (c == null) return NotFound(new { message = "Không tìm thấy danh mục." });

        return Ok(new CategoryDto
        {
            Id = c.Id,
            Name = c.Name,
            Description = c.Description,
            ImageUrl = c.ImageUrl,
            DisplayOrder = c.DisplayOrder,
            IsActive = c.IsActive,
            ProductCount = c.Products.Count,
            CreatedAt = c.CreatedAt
        });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost]
    [Consumes("multipart/form-data")]
    public async Task<IActionResult> Create([FromForm] CreateCategoryDto dto)
    {
        string? imageUrl = null;
        if (dto.ImageFile != null && dto.ImageFile.Length > 0)
        {
            imageUrl = await _fileStorage.SaveFileAsync(dto.ImageFile, "categories");
        }

        var category = new Category
        {
            Name = dto.Name,
            Description = dto.Description,
            ImageUrl = imageUrl,
            DisplayOrder = dto.DisplayOrder,
            IsActive = true,
            CreatedAt = DateTime.UtcNow
        };

        _context.Categories.Add(category);
        await _context.SaveChangesAsync();

        return CreatedAtAction(nameof(GetById), new { id = category.Id }, new CategoryDto
        {
            Id = category.Id,
            Name = category.Name,
            Description = category.Description,
            ImageUrl = category.ImageUrl,
            DisplayOrder = category.DisplayOrder,
            IsActive = category.IsActive,
            ProductCount = 0,
            CreatedAt = category.CreatedAt
        });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("{id}")]
    [Consumes("multipart/form-data")]
    public async Task<IActionResult> Update(int id, [FromForm] UpdateCategoryDto dto)
    {
        var category = await _context.Categories.FindAsync(id);
        if (category == null) return NotFound(new { message = "Không tìm thấy danh mục." });

        category.Name = dto.Name;
        category.Description = dto.Description;
        category.DisplayOrder = dto.DisplayOrder;
        category.IsActive = dto.IsActive;
        category.UpdatedAt = DateTime.UtcNow;

        // Synchronous Image update & old image deletion
        if (dto.ImageFile != null && dto.ImageFile.Length > 0)
        {
            if (!string.IsNullOrEmpty(category.ImageUrl))
            {
                _fileStorage.DeleteFile(category.ImageUrl);
            }
            category.ImageUrl = await _fileStorage.SaveFileAsync(dto.ImageFile, "categories");
        }

        await _context.SaveChangesAsync();
        return Ok(new { message = "Cập nhật danh mục thành công.", category });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("{id}")]
    public async Task<IActionResult> Delete(int id)
    {
        var category = await _context.Categories
            .Include(c => c.Products)
            .FirstOrDefaultAsync(c => c.Id == id);

        if (category == null) return NotFound(new { message = "Không tìm thấy danh mục." });

        // MANDATORY CONSTRAINT CHECK: Kiểm tra danh mục có đang chứa sản phẩm hay không
        if (category.Products.Any())
        {
            return BadRequest(new
            {
                message = $"Không thể xóa danh mục '{category.Name}' vì đang có {category.Products.Count} sản phẩm liên kết. Vui lòng chuyển hoặc xóa sản phẩm trước!"
            });
        }

        // PHYSICAL FILE CLEANUP ON SERVER
        if (!string.IsNullOrEmpty(category.ImageUrl))
        {
            _fileStorage.DeleteFile(category.ImageUrl);
        }

        _context.Categories.Remove(category);
        await _context.SaveChangesAsync();

        return Ok(new { message = $"Đã xóa danh mục '{category.Name}' và tệp hình ảnh liên quan thành công." });
    }
}
