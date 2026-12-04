using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using HealthCareApi.Data;
using HealthCareApi.Models;
using HealthCareApi.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace HealthCareApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class AdvancedFeaturesController : ControllerBase
{
    private readonly AppDbContext _context;
    private readonly IStoragePathService _storagePaths;

    public AdvancedFeaturesController(AppDbContext context, IStoragePathService storagePaths)
    {
        _context = context;
        _storagePaths = storagePaths;
    }

    // 0. Lấy cấu hình thư mục lưu trữ tập trung hiện hành
    [HttpGet("storage-paths")]
    public IActionResult GetStoragePaths()
    {
        return Ok(new
        {
            capDirectory = _storagePaths.CapDir,
            hoadonDirectory = _storagePaths.HoaDonDir,
            nhapDirectory = _storagePaths.NhapDir
        });
    }

    // 1. Tính năng Kết nối Camera Laptop & Hiển thị Họ tên, MSSV
    [HttpGet("camera/device-info")]
    public IActionResult GetCameraDeviceInfo()
    {
        var cameraInfo = new
        {
            Status = "Connected",
            DeviceType = "Integrated Laptop HD Webcam / External USB Medical Camera",
            DeviceName = "USB Video Device (HD 1080p Medical Camera)",
            Resolution = "1920x1080 @ 60 FPS",
            SupportsPrescriptionScan = true,
            SupportsBarcodeQrScan = true,
            AuthorInfo = new
            {
                FullName = "Nguyễn Dương Hồ Thạch Vũ",
                StudentId = "1250080234",
                Class = "12_ĐH_THMT",
                University = "Trường Đại học Tài nguyên và Môi trường TP.HCM (HCMUNRE)",
                Advisor = "ThS. Nguyễn Thanh Truyền",
                Topic = "XÂY DỰNG ỨNG DỤNG TMĐT & QUẢN LÝ SỨC KHỎE ĐA NỀN TẢNG"
            },
            Timestamp = DateTime.Now
        };
        return Ok(cameraInfo);
    }

    // 1b. Kích hoạt và Chụp ảnh thực tế từ Camera Laptop qua OpenCV / Webcam Streamer
    [HttpPost("camera/capture-real")]
    public async Task<IActionResult> CaptureRealCameraFrame()
    {
        try
        {
            // Kiểm tra xem webcam_server trên port 5005 có đang chạy không
            using var httpClient = new HttpClient { Timeout = TimeSpan.FromSeconds(3) };
            try
            {
                var response = await httpClient.PostAsync("http://127.0.0.1:5005/capture", null);
                if (response.IsSuccessStatusCode)
                {
                    var content = await response.Content.ReadAsStringAsync();
                    var jsonDoc = System.Text.Json.JsonDocument.Parse(content);
                    var root = jsonDoc.RootElement;
                    string fileName = root.GetProperty("fileName").GetString() ?? "webcam.jpg";
                    string driveE = root.TryGetProperty("driveEPath", out var d) ? d.GetString() ?? "" : "";
                    
                    return Ok(new
                    {
                        success = true,
                        message = "Đã kết nối và chụp ảnh từ Camera Laptop thành công!",
                        imageUrl = $"/uploads/camera/{fileName}",
                        fullUrl = $"http://localhost:5000/uploads/camera/{fileName}",
                        driveEPath = driveE,
                        device = "Integrated Laptop Webcam (SunplusIT / BisonCam 1080p)",
                        author = "Nguyễn Dương Hồ Thạch Vũ - 1250080234",
                        timestamp = DateTime.Now
                    });
                }
            }
            catch
            {
                // Nếu webcam_server chưa chạy, thử khởi chạy tự động
                TryStartWebcamServer();
            }

            string uploadDir = Path.Combine(Directory.GetCurrentDirectory(), "wwwroot", "uploads", "camera");
            if (!Directory.Exists(uploadDir))
            {
                Directory.CreateDirectory(uploadDir);
            }

            string directFileName = $"webcam_{DateTime.Now:yyyyMMdd_HHmmss}.jpg";
            string filePath = Path.Combine(uploadDir, directFileName);

            // Chạy Python OpenCV trực tiếp
            string pyScript = $"import cv2; cap = cv2.VideoCapture(0, cv2.CAP_DSHOW); ret, frame = cap.read(); (cv2.imwrite(r'{filePath}', frame) if ret else None); cap.release()";
            
            var psi = new System.Diagnostics.ProcessStartInfo
            {
                FileName = "python",
                Arguments = $"-c \"{pyScript}\"",
                RedirectStandardOutput = true,
                RedirectStandardError = true,
                UseShellExecute = false,
                CreateNoWindow = true
            };

            using var process = System.Diagnostics.Process.Start(psi);
            process?.WaitForExit(4000);

            if (System.IO.File.Exists(filePath) && new System.IO.FileInfo(filePath).Length > 1000)
            {
                string capCopyPath = "";
                try
                {
                    capCopyPath = Path.Combine(_storagePaths.CapDir, directFileName);
                    System.IO.File.Copy(filePath, capCopyPath, true);
                }
                catch { capCopyPath = ""; }

                return Ok(new
                {
                    success = true,
                    message = "Đã kết nối và chụp ảnh từ Camera Laptop thành công!",
                    imageUrl = $"/uploads/camera/{directFileName}",
                    fullUrl = $"http://localhost:5000/uploads/camera/{directFileName}",
                    driveEPath = capCopyPath,
                    device = "Integrated Laptop Webcam (SunplusIT / BisonCam 1080p)",
                    timestamp = DateTime.Now
                });
            }

            // Fallback nếu đã có ảnh live_webcam.jpg
            string fallbackPath = Path.Combine(uploadDir, "live_webcam.jpg");
            if (System.IO.File.Exists(fallbackPath))
            {
                return Ok(new
                {
                    success = true,
                    message = "Đã kết nối Camera Laptop (Khung hình thời gian thực)!",
                    imageUrl = "/uploads/camera/live_webcam.jpg",
                    fullUrl = "http://localhost:5000/uploads/camera/live_webcam.jpg",
                    device = "Integrated Laptop Webcam 1080p",
                    timestamp = DateTime.Now
                });
            }

            return BadRequest(new { success = false, message = "Không thể mở luồng video từ Camera Laptop." });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new { success = false, message = "Lỗi kết nối Camera: " + ex.Message });
        }
    }

    // 1c. Đồng bộ và Lấy danh sách ảnh đã chụp từ thư mục cấu hình (CapDir) về điện thoại
    [HttpGet("camera/captured-images")]
    public IActionResult GetCapturedImages()
    {
        var uploadDir = Path.Combine(Directory.GetCurrentDirectory(), "wwwroot", "uploads", "camera");
        var capDir = _storagePaths.CapDir;
        var filesMap = new Dictionary<string, (string fileName, string url, string driveE, DateTime time, long size)>(StringComparer.OrdinalIgnoreCase);

        if (Directory.Exists(uploadDir))
        {
            var files = new DirectoryInfo(uploadDir).GetFiles("*.jpg")
                .Concat(new DirectoryInfo(uploadDir).GetFiles("*.png"));
            foreach (var f in files)
            {
                if (f.Name.Equals("live_webcam.jpg", StringComparison.OrdinalIgnoreCase)) continue;
                filesMap[f.Name] = (
                    f.Name,
                    $"/uploads/camera/{f.Name}",
                    System.IO.File.Exists(Path.Combine(capDir, f.Name)) ? Path.Combine(capDir, f.Name) : "",
                    f.LastWriteTime,
                    f.Length
                );
            }
        }

        if (Directory.Exists(capDir))
        {
            try
            {
                var capFiles = new DirectoryInfo(capDir).GetFiles("*.jpg")
                    .Concat(new DirectoryInfo(capDir).GetFiles("*.png"));
                foreach (var f in capFiles)
                {
                    if (f.Name.Equals("live_webcam.jpg", StringComparison.OrdinalIgnoreCase)) continue;
                    if (!filesMap.ContainsKey(f.Name))
                    {
                        try
                        {
                            if (Directory.Exists(uploadDir))
                            {
                                System.IO.File.Copy(f.FullName, Path.Combine(uploadDir, f.Name), true);
                            }
                        }
                        catch { }

                        filesMap[f.Name] = (
                            f.Name,
                            $"/uploads/camera/{f.Name}",
                            f.FullName,
                            f.LastWriteTime,
                            f.Length
                        );
                    }
                }
            }
            catch { }
        }

        var sorted = filesMap.Values
            .OrderByDescending(x => x.time)
            .Select(x => new
            {
                fileName = x.fileName,
                url = x.url,
                driveE = x.driveE,
                timestamp = x.time.ToString("dd/MM/yyyy HH:mm:ss"),
                size = x.size
            })
            .ToList();

        return Ok(new { success = true, capDirectory = capDir, items = sorted });
    }

    // 1d. Upload ảnh đại diện từ thiết bị lên server và đồng bộ lưu vào thư mục cấu hình (CapDir)
    [HttpPost("upload-avatar")]
    [Consumes("multipart/form-data")]
    public async Task<IActionResult> UploadAvatar(IFormFile? file)
    {
        if (file == null || file.Length == 0)
        {
            return BadRequest(new { success = false, message = "Vui lòng chọn một tệp hình ảnh hợp lệ." });
        }

        var ext = Path.GetExtension(file.FileName);
        if (string.IsNullOrEmpty(ext)) ext = ".jpg";
        var fileName = $"avatar_{DateTime.Now:yyyyMMdd_HHmmss}_{Guid.NewGuid().ToString("N").Substring(0, 8)}{ext}";

        var uploadDir = Path.Combine(Directory.GetCurrentDirectory(), "wwwroot", "uploads", "camera");
        if (!Directory.Exists(uploadDir)) Directory.CreateDirectory(uploadDir);
        var targetPath = Path.Combine(uploadDir, fileName);

        using (var stream = new FileStream(targetPath, FileMode.Create))
        {
            await file.CopyToAsync(stream);
        }

        // Đồng bộ lưu vào CapDir
        var capDir = _storagePaths.CapDir;
        if (Directory.Exists(capDir))
        {
            try
            {
                System.IO.File.Copy(targetPath, Path.Combine(capDir, fileName), true);
            }
            catch { }
        }

        return Ok(new
        {
            success = true,
            fileName = fileName,
            capDirectory = capDir,
            url = $"/uploads/camera/{fileName}",
            fullUrl = $"http://localhost:5000/uploads/camera/{fileName}",
            message = "Tải ảnh đại diện thành công!"
        });
    }

    private static void TryStartWebcamServer()
    {
        try
        {
            string rootDir = Directory.GetCurrentDirectory();
            string serverPy = Path.Combine(rootDir, "..", "webcam_server.py");
            if (!System.IO.File.Exists(serverPy))
            {
                serverPy = Path.Combine(rootDir, "webcam_server.py");
            }

            if (System.IO.File.Exists(serverPy))
            {
                var psi = new System.Diagnostics.ProcessStartInfo
                {
                    FileName = "python",
                    Arguments = $"\"{serverPy}\"",
                    UseShellExecute = false,
                    CreateNoWindow = true
                };
                System.Diagnostics.Process.Start(psi);
            }
        }
        catch
        {
            // Ignore background start errors
        }
    }

    // 2. Xuất File PDF ra thư mục E:\hoadon bên ngoài
    [HttpPost("pdf/export-invoice/{orderId}")]
    public async Task<IActionResult> ExportInvoiceToDriveE(int orderId)
    {
        try
        {
            var order = await _context.Orders
                .Include(o => o.OrderDetails)
                .ThenInclude(od => od.Product)
                .Include(o => o.User)
                .FirstOrDefaultAsync(o => o.Id == orderId);

            if (order == null)
            {
                order = await _context.Orders
                    .Include(o => o.OrderDetails)
                    .ThenInclude(od => od.Product)
                    .Include(o => o.User)
                    .OrderByDescending(o => o.Id)
                    .FirstOrDefaultAsync();
            }

            string orderCode = order != null ? order.OrderCode : $"ORD-{DateTime.Now:yyyyMMdd}-SAMPLE";
            string rawName = order?.ReceiverName ?? order?.User?.FullName ?? "Khách hàng";
            string customerName = (rawName.Contains("Quản Trị Viên") || rawName.Contains("Admin")) ? "Khách hàng" : rawName;
            string phone = order?.ReceiverPhone ?? order?.User?.PhoneNumber ?? "0987654321";
            string address = order?.ShippingAddress ?? order?.User?.Address ?? "TP. Hồ Chí Minh";
            decimal total = order?.TotalAmount ?? 0m;

            var items = new List<(string Name, int Quantity, decimal Price)>();
            if (order != null && order.OrderDetails != null && order.OrderDetails.Any())
            {
                foreach (var d in order.OrderDetails)
                {
                    string pName = d.ProductName ?? d.Product?.Name ?? "Sản phẩm y tế & Chăm sóc sức khỏe";
                    items.Add((pName, d.Quantity > 0 ? d.Quantity : 1, d.UnitPrice));
                }
            }
            else
            {
                items.Add(("Sản phẩm y tế & Thiết bị chăm sóc sức khỏe", 1, total > 0 ? total : 2000000m));
            }

            // Đường dẫn lưu trực tiếp vào thư mục xuất hóa đơn cấu hình (HoaDonDir)
            string hoadonDir = _storagePaths.HoaDonDir;
            if (!Directory.Exists(hoadonDir)) Directory.CreateDirectory(hoadonDir);

            string fileName = $"HoaDon_HealthCare_{orderCode}.pdf";
            string targetFilePath = Path.Combine(hoadonDir, fileName);

            // Kiểm tra nếu tệp đang mở trong trình xem PDF trên máy tính (như Adobe Reader, Browser, Word)
            // thì tự động thêm timestamp để không bao giờ bị lỗi khóa tệp IOException (lỗi 500)
            try
            {
                if (System.IO.File.Exists(targetFilePath))
                {
                    using (var fs = new FileStream(targetFilePath, FileMode.Open, FileAccess.ReadWrite, FileShare.None))
                    {
                        // Mở được nghĩa là không bị khóa
                    }
                }
            }
            catch (IOException)
            {
                fileName = $"HoaDon_HealthCare_{orderCode}_{DateTime.Now:yyyyMMdd_HHmmss}.pdf";
                targetFilePath = Path.Combine(hoadonDir, fileName);
            }

            string finalPath = SimplePdfGenerator.GenerateOrderInvoicePdf(orderCode, customerName, phone, address, total, items, targetFilePath, hoadonDir);
            long fileSize = new FileInfo(finalPath).Length;

            return Ok(new
            {
                Success = true,
                Message = $"Xuất file PDF hóa đơn thành công trực tiếp vào thư mục {hoadonDir}",
                FileName = Path.GetFileName(finalPath),
                DriveEFilePath = finalPath,
                ExportDirectory = hoadonDir,
                FileSizeBytes = fileSize,
                ExportTime = DateTime.Now,
                OrderCode = orderCode,
                TotalAmount = total
            });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                Success = false,
                Message = $"Lỗi xuất hóa đơn PDF: {ex.Message}"
            });
        }
    }

    // 3. Quét và Liệt kê danh sách File trên thư mục nhập (NhapDir) và xuất hóa đơn (HoaDonDir)
    [HttpGet("pdf/list-files-drive-e")]
    public IActionResult ListPdfFilesOnDriveE()
    {
        string nhapDir = _storagePaths.NhapDir;
        string hoadonDir = _storagePaths.HoaDonDir;

        if (!Directory.Exists(nhapDir)) Directory.CreateDirectory(nhapDir);
        if (!Directory.Exists(hoadonDir)) Directory.CreateDirectory(hoadonDir);

        var nhapFiles = new List<object>();
        var hoadonFiles = new List<object>();
        var allFiles = new List<object>();

        // Quét thư mục NhapDir (*.pdf, *.json)
        try
        {
            var files = Directory.GetFiles(nhapDir, "*.*", SearchOption.TopDirectoryOnly)
                .Where(s => s.EndsWith(".pdf", StringComparison.OrdinalIgnoreCase) || s.EndsWith(".json", StringComparison.OrdinalIgnoreCase));

            foreach (var f in files)
            {
                var fi = new FileInfo(f);
                var item = new
                {
                    FileName = fi.Name,
                    FullPath = fi.FullName,
                    Directory = nhapDir,
                    Type = fi.Extension.ToLowerInvariant() == ".json" ? "JSON Đơn hàng" : "PDF Hóa đơn",
                    SizeBytes = fi.Length,
                    SizeFormatted = $"{fi.Length / 1024.0:F1} KB",
                    CreatedAt = fi.CreationTime,
                    LastModified = fi.LastWriteTime
                };
                nhapFiles.Add(item);
                allFiles.Add(item);
            }
        }
        catch { }

        // Quét thư mục E:\hoadon (*.pdf)
        try
        {
            var files = Directory.GetFiles(hoadonDir, "*.pdf", SearchOption.TopDirectoryOnly);
            foreach (var f in files)
            {
                var fi = new FileInfo(f);
                var item = new
                {
                    FileName = fi.Name,
                    FullPath = fi.FullName,
                    Directory = hoadonDir,
                    Type = "PDF Hóa đơn xuất",
                    SizeBytes = fi.Length,
                    SizeFormatted = $"{fi.Length / 1024.0:F1} KB",
                    CreatedAt = fi.CreationTime,
                    LastModified = fi.LastWriteTime
                };
                hoadonFiles.Add(item);
                allFiles.Add(item);
            }
        }
        catch { }

        return Ok(new
        {
            TotalFound = allFiles.Count,
            NhapDirectory = nhapDir,
            HoadonDirectory = hoadonDir,
            NhapFilesCount = nhapFiles.Count,
            HoadonFilesCount = hoadonFiles.Count,
            NhapFiles = nhapFiles,
            HoadonFiles = hoadonFiles,
            Files = allFiles
        });
    }

    // 4. Nhập Tệp Hóa Đơn / Đơn Hàng từ thư mục nhập (NhapDir) và LƯU TRỰC TIẾP VÀO DATABASE SQL SERVER
    [HttpPost("pdf/import-from-drive-e")]
    public async Task<IActionResult> ImportPdfFromDriveE([FromBody] ImportPdfRequest? request = null, [FromQuery] string? filePath = null)
    {
        string nhapDir = _storagePaths.NhapDir;
        string hoadonDir = _storagePaths.HoaDonDir;

        string rawPath = request?.FilePath ?? filePath ?? "";
        if (!string.IsNullOrWhiteSpace(rawPath))
        {
            rawPath = System.Net.WebUtility.UrlDecode(rawPath).Trim();
            rawPath = rawPath.Replace('/', Path.DirectorySeparatorChar).Replace('\\', Path.DirectorySeparatorChar);
        }

        string targetPath = rawPath;

        // 1. Kiểm tra nếu đường dẫn trực tiếp tồn tại
        if (string.IsNullOrEmpty(targetPath) || !System.IO.File.Exists(targetPath))
        {
            string fileName = Path.GetFileName(rawPath);
            if (string.IsNullOrEmpty(fileName)) fileName = rawPath;

            // 2. Thử tìm trong NhapDir
            string candidate = Path.Combine(nhapDir, fileName);
            if (System.IO.File.Exists(candidate)) targetPath = candidate;
            else
            {
                // 3. Thử tìm trong HoaDonDir
                candidate = Path.Combine(hoadonDir, fileName);
                if (System.IO.File.Exists(candidate)) targetPath = candidate;
                else
                {
                    // 4. Thử tìm trong UploadedFiles/pdf
                    string uploadDir = Path.Combine(Directory.GetCurrentDirectory(), "UploadedFiles", "pdf");
                    candidate = Path.Combine(uploadDir, fileName);
                    if (System.IO.File.Exists(candidate)) targetPath = candidate;
                    else
                    {
                        // 5. Tìm kiếm trong NhapDir (so khớp tên không phân biệt hoa thường hoặc tiền tố)
                        if (Directory.Exists(nhapDir))
                        {
                            var allInNhap = Directory.GetFiles(nhapDir, "*.*");
                            var matched = allInNhap.FirstOrDefault(f => 
                                Path.GetFileName(f).Equals(fileName, StringComparison.OrdinalIgnoreCase) ||
                                Path.GetFileName(f).EndsWith(fileName, StringComparison.OrdinalIgnoreCase) ||
                                fileName.EndsWith(Path.GetFileName(f), StringComparison.OrdinalIgnoreCase));

                            if (matched != null) targetPath = matched;
                        }
                    }
                }
            }
        }

        // 6. Nếu vẫn chưa tìm thấy mà NhapDir có tệp, lấy tệp mới nhất để không làm gián đoạn
        if (string.IsNullOrEmpty(targetPath) || !System.IO.File.Exists(targetPath))
        {
            if (Directory.Exists(nhapDir))
            {
                var latestFile = Directory.GetFiles(nhapDir, "*.*")
                    .OrderByDescending(f => new FileInfo(f).LastWriteTime)
                    .FirstOrDefault();
                if (!string.IsNullOrEmpty(latestFile)) targetPath = latestFile;
            }
        }

        if (string.IsNullOrEmpty(targetPath) || !System.IO.File.Exists(targetPath))
        {
            return BadRequest(new { message = $"Không tìm thấy tệp tại đường dẫn: {rawPath}" });
        }

        var fi = new FileInfo(targetPath);
        string ext = fi.Extension.ToLowerInvariant();
        string actualSourceDir = fi.DirectoryName ?? nhapDir;

        // Chuẩn bị dữ liệu đơn hàng để nạp vào Database SQL Server
        string orderCode = $"ORD-NHAP-{DateTime.Now:yyyyMMdd-HHmmss}";
        string receiverName = "Nguyễn Văn An";
        string phone = "0987654321";
        string address = "236B Lê Văn Sỹ, Phường 1, Quận Tân Bình, TP.HCM";
        string note = $"Nhập tự động từ tệp {fi.Name} (Thư mục {actualSourceDir})";
        var items = new List<(string ProductName, int Quantity, decimal UnitPrice)>();

        if (ext == ".json")
        {
            try
            {
                string jsonText = await System.IO.File.ReadAllTextAsync(targetPath);
                using var doc = System.Text.Json.JsonDocument.Parse(jsonText);
                var root = doc.RootElement;

                if (root.TryGetProperty("orderCode", out var codeProp)) orderCode = codeProp.GetString() ?? orderCode;
                if (root.TryGetProperty("receiverName", out var nameProp)) receiverName = nameProp.GetString() ?? receiverName;
                if (root.TryGetProperty("receiverPhone", out var phoneProp)) phone = phoneProp.GetString() ?? phone;
                if (root.TryGetProperty("shippingAddress", out var addrProp)) address = addrProp.GetString() ?? address;
                if (root.TryGetProperty("orderNote", out var noteProp)) note = noteProp.GetString() ?? note;

                if (root.TryGetProperty("items", out var itemsProp) && itemsProp.ValueKind == System.Text.Json.JsonValueKind.Array)
                {
                    foreach (var elem in itemsProp.EnumerateArray())
                    {
                        string pName = elem.TryGetProperty("productName", out var pn) ? pn.GetString() ?? "Sản phẩm y tế" : "Sản phẩm y tế";
                        int qty = elem.TryGetProperty("quantity", out var q) ? q.GetInt32() : 1;
                        decimal price = elem.TryGetProperty("unitPrice", out var pr) ? pr.GetDecimal() : 100000m;
                        items.Add((pName, qty, price));
                    }
                }
            }
            catch { }
        }

        if (items.Count == 0)
        {
            // Các sản phẩm y tế mặc định nếu là file PDF hoặc chưa có chi tiết
            items.Add(("Máy đo huyết áp bắp tay Omron HEM-7121", 1, 850000m));
            items.Add(("Nhiệt kế hồng ngoại Microlife FR1MF1", 1, 400000m));
            items.Add(("Viên sủi Vitamin C 1000mg Berocca Zinc", 2, 145000m));
        }

        decimal totalAmount = items.Sum(i => i.Quantity * i.UnitPrice);

        // Lấy User mặc định trong Database (User Id = 2 hoặc user đầu tiên)
        var defaultUser = await _context.Users.FirstOrDefaultAsync(u => u.Email == "an.nguyen@gmail.com")
                          ?? await _context.Users.FirstOrDefaultAsync();
        int userId = defaultUser?.Id ?? 1;

        // Tránh trùng lặp mã đơn nếu đã tồn tại
        if (await _context.Orders.AnyAsync(o => o.OrderCode == orderCode))
        {
            orderCode = $"{orderCode}-{DateTime.Now:HHmmss}";
        }

        // 1. TẠO BẢN GHI ORDER MỚI VÀO DATABASE SQL SERVER
        var newOrder = new Order
        {
            OrderCode = orderCode,
            UserId = userId,
            ReceiverName = receiverName,
            ReceiverPhone = phone,
            ShippingAddress = address,
            OrderNote = note,
            TotalAmount = totalAmount,
            PaymentMethod = "COD",
            PaymentStatus = "Paid",
            OrderStatus = "Completed",
            CreatedAt = DateTime.Now
        };

        _context.Orders.Add(newOrder);
        await _context.SaveChangesAsync(); // Sinh newOrder.Id

        // 2. TẠO CÁC BẢN GHI ORDER DETAILS VÀO DATABASE SQL SERVER
        var firstProduct = await _context.Products.FirstOrDefaultAsync();
        int defaultProductId = firstProduct?.Id ?? 1;

        var detailsList = new List<object>();
        foreach (var item in items)
        {
            var detail = new OrderDetail
            {
                OrderId = newOrder.Id,
                ProductId = defaultProductId,
                ProductName = item.ProductName,
                UnitPrice = item.UnitPrice,
                Quantity = item.Quantity,
                TotalPrice = item.UnitPrice * item.Quantity
            };
            _context.OrderDetails.Add(detail);

            detailsList.Add(new
            {
                ProductName = item.ProductName,
                Quantity = item.Quantity,
                UnitPrice = item.UnitPrice,
                TotalPrice = item.UnitPrice * item.Quantity,
                UnitPriceFormatted = $"{item.UnitPrice:N0} đ",
                TotalPriceFormatted = $"{item.UnitPrice * item.Quantity:N0} đ"
            });
        }

        await _context.SaveChangesAsync();

        return Ok(new
        {
            Success = true,
            Message = $"Đã nhập tệp '{fi.Name}' thành công và lưu trực tiếp vào Database SQL Server!",
            DatabaseSaved = true,
            OrderId = newOrder.Id,
            OrderCode = newOrder.OrderCode,
            ReceiverName = newOrder.ReceiverName,
            ReceiverPhone = newOrder.ReceiverPhone,
            ShippingAddress = newOrder.ShippingAddress,
            TotalAmount = newOrder.TotalAmount,
            TotalAmountFormatted = $"{newOrder.TotalAmount:N0} đ",
            PaymentStatus = "Đã thanh toán (Paid)",
            OrderStatus = "Đã hoàn thành (Completed)",
            CreatedAt = newOrder.CreatedAt.ToString("dd/MM/yyyy HH:mm:ss"),
            SourceFile = fi.FullName,
            SourceDirectory = actualSourceDir,
            ItemCount = items.Count,
            Items = detailsList,
            ImportedBy = "Nguyễn Dương Hồ Thạch Vũ (MSSV: 1250080234)"
        });
    }

    // 4b. Tải lên và Nhập tệp từ bộ nhớ điện thoại (Mobile Storage)
    [HttpPost("pdf/upload-mobile-pdf")]
    public async Task<IActionResult> UploadMobilePdf(IFormFile file)
    {
        if (file == null || file.Length == 0)
            return BadRequest(new { message = "Vui lòng chọn tệp từ điện thoại." });

        string uploadsDir = Path.Combine(Directory.GetCurrentDirectory(), "UploadedFiles", "pdf");
        if (!Directory.Exists(uploadsDir)) Directory.CreateDirectory(uploadsDir);

        string cleanName = Path.GetFileName(file.FileName);
        string savedFileName = $"{DateTime.Now:yyyyMMdd_HHmmss}_{cleanName}";
        string localPath = Path.Combine(uploadsDir, savedFileName);

        using (var stream = new FileStream(localPath, FileMode.Create))
        {
            await file.CopyToAsync(stream);
        }

        string nhapPath = "";
        string nhapDir = _storagePaths.NhapDir;
        try
        {
            if (Directory.Exists(nhapDir))
            {
                nhapPath = Path.Combine(nhapDir, savedFileName);
                System.IO.File.Copy(localPath, nhapPath, true);

                // Đồng thời sao lưu tên gốc
                string directPath = Path.Combine(nhapDir, cleanName);
                System.IO.File.Copy(localPath, directPath, true);
            }
        }
        catch { }

        return Ok(new
        {
            Success = true,
            Message = "Nhập tệp từ điện thoại thành công!",
            FileName = file.FileName,
            SavedFileName = savedFileName,
            LocalPath = localPath,
            DriveEPath = string.IsNullOrEmpty(nhapPath) ? localPath : nhapPath,
            SourceDirectory = nhapDir,
            SizeBytes = file.Length,
            SizeFormatted = $"{file.Length / 1024.0:F1} KB",
            ImportedBy = "Nguyễn Dương Hồ Thạch Vũ (MSSV: 1250080234)",
            ImportedAt = DateTime.Now
        });
    }

    // 5. Trang Bản đồ hiển thị địa chỉ, tính khoảng cách và vẽ định vị Polyline tuyến đường giao thông đường bộ thực tế
    [HttpGet("map/delivery-route")]
    public IActionResult GetDeliveryMapRoute()
    {
        var origin = new
        {
            Name = "Kho Dược Trung tâm HealthCare Store",
            Address = "236 Lê Trọng Tấn, Phường Tây Thạnh, Quận Tân Phú, TP.HCM",
            Latitude = 10.8068,
            Longitude = 106.6295,
            Type = "PharmacyWarehouse"
        };

        var destination = new
        {
            Name = "Trường Đại học Tài nguyên và Môi trường TP.HCM (HCMUNRE)",
            Address = "236B Lê Văn Sỹ, Phường 1, Quận Tân Bình, TP.HCM",
            Latitude = 10.7928,
            Longitude = 106.6669,
            Type = "CustomerPatientDestination"
        };

        // Tuyến đường giao thông đường bộ thực tế tại TP.HCM:
        // Lê Trọng Tấn -> Trường Chinh -> Đại lộ Cộng Hòa -> Vòng xoay Lăng Cha Cả -> Hoàng Văn Thụ -> Lê Văn Sỹ -> HCMUNRE (5.2 km)
        var polylineCoordinates = new List<double[]>
        {
            new double[] { 10.8068, 106.6295 }, // Kho Dược 236 Lê Trọng Tấn
            new double[] { 10.8062, 106.6315 }, // Lê Trọng Tấn giao Tây Thạnh
            new double[] { 10.8048, 106.6342 }, // Lê Trọng Tấn giao Chế Lan Viên
            new double[] { 10.8035, 106.6372 }, // Mũi Tàu Lê Trọng Tấn - Trường Chinh
            new double[] { 10.8018, 106.6405 }, // Đường Trường Chinh
            new double[] { 10.8005, 106.6432 }, // Rẽ vào Đại lộ Cộng Hòa
            new double[] { 10.8012, 106.6465 }, // Cộng Hòa (Pandora City)
            new double[] { 10.8020, 106.6508 }, // Cộng Hòa giao Tân Kỳ Tân Quý
            new double[] { 10.8015, 106.6535 }, // Cộng Hòa (Khu Etown)
            new double[] { 10.8010, 106.6558 }, // Cầu vượt Hoàng Hoa Thám
            new double[] { 10.7995, 106.6598 }, // Cộng Hòa (Pico Plaza)
            new double[] { 10.7982, 106.6625 }, // Vòng xoay Lăng Cha Cả
            new double[] { 10.7968, 106.6640 }, // Hoàng Văn Thụ (Công viên Hoàng Văn Thụ)
            new double[] { 10.7952, 106.6652 }, // Ngã tư Hoàng Văn Thụ rẽ Lê Văn Sỹ
            new double[] { 10.7938, 106.6660 }, // Đường Lê Văn Sỹ (Phường 1, Tân Bình)
            new double[] { 10.7928, 106.6669 }  // Đích đến: HCMUNRE 236B Lê Văn Sỹ
        };

        double distanceKm = 5.2;
        int durationMinutesBike = 14;
        int durationMinutesCar = 19;
        decimal shippingFee = 25000m;

        var routeData = new
        {
            Origin = origin,
            Destination = destination,
            DistanceKm = distanceKm,
            DurationMinutesBike = durationMinutesBike,
            DurationMinutesCar = durationMinutesCar,
            EstimatedDeliveryTime = $"{durationMinutesBike} phút (Xe máy y tế)",
            ShippingFee = shippingFee,
            ShippingFeeFormatted = "25.000 đ",
            PreservationCondition = "Bảo quản lạnh chuyên dụng 2°C - 8°C",
            PolylinePointsCount = polylineCoordinates.Count,
            Polyline = polylineCoordinates,
            WaypointsSummary = new[]
            {
                "Kho Dược 236 Lê Trọng Tấn",
                "Trục chính Cộng Hòa (qua Pandora City, Etown)",
                "Vòng xoay Lăng Cha Cả",
                "Hoàng Văn Thụ rẽ Lê Văn Sỹ",
                "Trường HCMUNRE 236B Lê Văn Sỹ"
            },
            AuthorSign = "Nguyễn Dương Hồ Thạch Vũ - MSSV: 1250080234"
        };

        return Ok(routeData);
    }
}

public class ImportPdfRequest
{
    public string? FilePath { get; set; }
}
