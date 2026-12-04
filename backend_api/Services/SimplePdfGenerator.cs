using System;
using System.Collections.Generic;
using System.IO;
using QuestPDF.Drawing;
using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;

namespace HealthCareApi.Services;

public class SimplePdfGenerator
{
    static SimplePdfGenerator()
    {
        // Khởi tạo License miễn phí cho cộng đồng của QuestPDF
        QuestPDF.Settings.License = LicenseType.Community;
        
        try
        {
            var fontsDir = Environment.GetFolderPath(Environment.SpecialFolder.Fonts);
            if (string.IsNullOrWhiteSpace(fontsDir))
                fontsDir = @"C:\Windows\Fonts";

            foreach (var fontFile in new[] { "arial.ttf", "arialbd.ttf", "segoeui.ttf", "segoeuib.ttf" })
            {
                var fontPath = Path.Combine(fontsDir, fontFile);
                if (File.Exists(fontPath))
                    FontManager.RegisterFontFromFile(fontPath);
            }
        }
        catch { }
    }

    /// <summary>
    /// Tạo hóa đơn điện tử PDF chuẩn y tế chuyên nghiệp, hỗ trợ 100% tiếng Việt UTF-8 có dấu,
    /// kẻ bảng chuẩn chỉnh và lưu trực tiếp vào thư mục xuất hóa đơn đã cấu hình.
    /// </summary>
    public static string GenerateOrderInvoicePdf(
        string orderCode,
        string customerName,
        string phone,
        string address,
        decimal totalAmount,
        List<(string Name, int Quantity, decimal Price)> items,
        string targetFilePath,
        string? storageDirectory = null)
    {
        // Làm sạch tên khách hàng: loại bỏ chữ 'Quản Trị Viên' nếu tài khoản admin đặt hàng
        if (string.IsNullOrWhiteSpace(customerName) || customerName.Contains("Quản Trị Viên") || customerName.Contains("Admin"))
        {
            customerName = "Khách hàng";
        }

        // Đảm bảo thư mục đích tồn tại
        string? targetDir = Path.GetDirectoryName(targetFilePath);
        if (!string.IsNullOrEmpty(targetDir) && !Directory.Exists(targetDir))
        {
            Directory.CreateDirectory(targetDir);
        }
        string displayStorageDir = !string.IsNullOrWhiteSpace(storageDirectory)
            ? storageDirectory
            : (targetDir ?? "hoadon");

        // Tạo văn bản PDF chuyên nghiệp
        Document.Create(container =>
        {
            container.Page(page =>
            {
                page.Size(PageSizes.A4);
                page.Margin(28);
                page.PageColor(Colors.White);
                page.DefaultTextStyle(x => x.FontSize(9.5f).FontColor(Colors.Grey.Darken3));

                // 1. HEADER (TIÊU ĐỀ DOANH NGHIỆP & MÃ HÓA ĐƠN)
                page.Header().Column(col =>
                {
                    col.Item().Row(row =>
                    {
                        // Bên trái: Thông tin nhà thuốc / hệ sinh thái HealthCare
                        row.RelativeItem(3).Column(c =>
                        {
                            c.Item().Text("HEALTHCARE STORE")
                                .FontSize(16)
                                .Bold()
                                .FontColor("#00796B");

                            c.Item().Text("HỆ THỐNG THƯƠNG MẠI ĐIỆN TỬ & QUẢN LÝ SỨC KHỎE GIA ĐÌNH")
                                .FontSize(8.5f)
                                .Bold()
                                .FontColor(Colors.Grey.Darken2);

                            c.Item().PaddingTop(2).Text("Địa chỉ: 236 Lê Trọng Tấn, Phường Tây Thạnh, Quận Tân Phú, TP. Hồ Chí Minh")
                                .FontSize(8.5f);

                            c.Item().Text("Hotline: 1900 8888  |  Email: contact@healthcarestore.vn  |  Website: healthcarestore.vn")
                                .FontSize(8.5f);
                        });

                        // Bên phải: Tên hóa đơn & Mã hóa đơn
                        row.RelativeItem(2).Column(c =>
                        {
                            c.Item().AlignRight().Text("HÓA ĐƠN BÁN HÀNG")
                                .FontSize(15)
                                .Bold()
                                .FontColor("#00796B");

                            c.Item().AlignRight().Text("(HÓA ĐƠN ĐIỆN TỬ DƯỢC PHẨM & Y TẾ)")
                                .FontSize(8)
                                .Italic()
                                .FontColor(Colors.Grey.Darken1);

                            c.Item().PaddingTop(3).AlignRight().Text(text =>
                            {
                                text.Span("Mã HĐ: ").FontSize(9).Bold();
                                text.Span(orderCode).FontSize(10).Bold().FontColor(Colors.Red.Medium);
                            });

                            c.Item().AlignRight().Text($"Ngày xuất: {DateTime.Now:dd/MM/yyyy HH:mm:ss}")
                                .FontSize(8.5f)
                                .FontColor(Colors.Grey.Darken2);
                        });
                    });

                    // Đường kẻ trang trí chuyên nghiệp
                    col.Item().PaddingTop(8).PaddingBottom(10).LineHorizontal(1.5f).LineColor("#00796B");
                });

                // 2. CONTENT (THÔNG TIN KHÁCH HÀNG & BẢNG KẺ CHUẨN CHỈNH)
                page.Content().Column(col =>
                {
                    // KHỐI THÔNG TIN KHÁCH HÀNG & ĐƠN HÀNG
                    col.Item().Border(1).BorderColor("#B2DFDB").Background("#F4FBFB").Padding(10).Row(row =>
                    {
                        row.RelativeItem(1).Column(c =>
                        {
                            c.Item().Text(t =>
                            {
                                textSpan(t, "Khách hàng: ", customerName, true);
                            });
                            c.Item().PaddingTop(3).Text(t =>
                            {
                                textSpan(t, "Số điện thoại: ", phone, false);
                            });
                            c.Item().PaddingTop(3).Text(t =>
                            {
                                textSpan(t, "Địa chỉ nhận hàng: ", address, false);
                            });
                        });

                        row.RelativeItem(1).Column(c =>
                        {
                            c.Item().Text(t =>
                            {
                                textSpan(t, "Trạng thái đơn: ", "Đã xác nhận & Đóng gói", true);
                            });
                            c.Item().PaddingTop(3).Text(t =>
                            {
                                textSpan(t, "Thanh toán: ", "VietQR Napas 247 (Đã thanh toán)", false);
                            });
                            c.Item().PaddingTop(3).Text(t =>
                            {
                                textSpan(t, "Lưu trữ máy chủ: ", displayStorageDir, false);
                            });
                        });
                    });

                    col.Item().PaddingTop(12);

                    // BẢNG DANH SÁCH CHI TIẾT SẢN PHẨM (KẺ BẢNG CHUẨN CHỈNH ĐẦY ĐỦ VIỀN KHUNG Ô)
                    col.Item().Table(table =>
                    {
                        table.ColumnsDefinition(columns =>
                        {
                            columns.ConstantColumn(35);   // STT
                            columns.RelativeColumn(5);    // Tên thuốc / Sản phẩm
                            columns.ConstantColumn(50);   // Số lượng
                            columns.RelativeColumn(2.2f); // Đơn giá
                            columns.RelativeColumn(2.5f); // Thành tiền
                        });

                        // Tiêu đề bảng - Viền khung ô đầy đủ
                        table.Header(header =>
                        {
                            header.Cell().Background("#00796B").Border(0.5f).BorderColor("#004D40").PaddingVertical(7).PaddingHorizontal(4).AlignCenter().Text("STT").Bold().FontColor(Colors.White);
                            header.Cell().Background("#00796B").Border(0.5f).BorderColor("#004D40").PaddingVertical(7).PaddingHorizontal(6).AlignLeft().Text("Tên sản phẩm y tế / Thuốc").Bold().FontColor(Colors.White);
                            header.Cell().Background("#00796B").Border(0.5f).BorderColor("#004D40").PaddingVertical(7).PaddingHorizontal(4).AlignCenter().Text("SL").Bold().FontColor(Colors.White);
                            header.Cell().Background("#00796B").Border(0.5f).BorderColor("#004D40").PaddingVertical(7).PaddingHorizontal(6).AlignRight().Text("Đơn giá (đ)").Bold().FontColor(Colors.White);
                            header.Cell().Background("#00796B").Border(0.5f).BorderColor("#004D40").PaddingVertical(7).PaddingHorizontal(6).AlignRight().Text("Thành tiền (đ)").Bold().FontColor(Colors.White);
                        });

                        // Các dòng sản phẩm - Kẻ viền ô đầy đủ chuẩn chỉnh
                        int stt = 1;
                        foreach (var item in items)
                        {
                            var bg = stt % 2 == 0 ? "#F9FBFB" : "#FFFFFF";
                            decimal itemTotal = item.Quantity * item.Price;

                            table.Cell().Background(bg).Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(7).PaddingHorizontal(4).AlignCenter().Text(stt.ToString());
                            table.Cell().Background(bg).Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(7).PaddingHorizontal(6).AlignLeft().Text(item.Name ?? "Sản phẩm y tế").Bold();
                            table.Cell().Background(bg).Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(7).PaddingHorizontal(4).AlignCenter().Text(item.Quantity.ToString());
                            table.Cell().Background(bg).Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(7).PaddingHorizontal(6).AlignRight().Text($"{item.Price:N0}");
                            table.Cell().Background(bg).Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(7).PaddingHorizontal(6).AlignRight().Text($"{itemTotal:N0}").Bold().FontColor("#00796B");

                            stt++;
                        }

                        // Dòng phụ: Thuế VAT & Phí vận chuyển
                        table.Cell().ColumnSpan(4).Background("#FAFAFA").Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(5).PaddingHorizontal(8).AlignRight().Text("Thuế VAT (Y tế 0%):").FontSize(9).FontColor(Colors.Grey.Darken1);
                        table.Cell().Background("#FAFAFA").Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(5).PaddingHorizontal(6).AlignRight().Text("0 đ").FontSize(9).FontColor(Colors.Grey.Darken1);

                        table.Cell().ColumnSpan(4).Background("#FAFAFA").Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(5).PaddingHorizontal(8).AlignRight().Text("Phí giao hàng:").FontSize(9).FontColor(Colors.Grey.Darken1);
                        table.Cell().Background("#FAFAFA").Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(5).PaddingHorizontal(6).AlignRight().Text("Miễn phí").FontSize(9).FontColor(Colors.Grey.Darken1);

                        // Dòng tổng kết tiền chuẩn chỉnh nằm ngay trong bảng
                        table.Cell().ColumnSpan(4).Background("#F0F7F7").Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(8).PaddingHorizontal(8).AlignRight().Text("TỔNG CỘNG TIỀN THANH TOÁN:").Bold().FontSize(10.5f).FontColor(Colors.Red.Medium);
                        table.Cell().Background("#F0F7F7").Border(0.5f).BorderColor("#B2DFDB").PaddingVertical(8).PaddingHorizontal(6).AlignRight().Text($"{totalAmount:N0} đ").Bold().FontSize(11.5f).FontColor(Colors.Red.Medium);
                    });

                    col.Item().PaddingTop(24);

                    // CHỮ KÝ XÁC NHẬN (2 CỘT CHUẨN DOANH NGHIỆP - ĐỂ TRỐNG PHẦN NGƯỜI MUA KÝ)
                    col.Item().Row(row =>
                    {
                        row.RelativeItem().Column(c =>
                        {
                            c.Item().AlignCenter().Text("NGƯỜI MUA HÀNG").Bold().FontSize(9.5f);
                            c.Item().AlignCenter().Text("(Ký, ghi rõ họ tên)").FontSize(8).Italic();
                            // Để trống khu vực ký tên, không in chữ 'Quản Trị Viên'
                            c.Item().PaddingTop(45).Text("");
                        });

                        row.RelativeItem().Column(c =>
                        {
                            c.Item().AlignCenter().Text("ĐẠI DIỆN BÁN HÀNG / THỦ KHO").Bold().FontSize(9.5f);
                            c.Item().AlignCenter().Text("(Ký, đóng dấu điện tử)").FontSize(8).Italic();
                            c.Item().PaddingTop(45).AlignCenter().Text("Dược sĩ phụ trách").FontSize(9.5f).Bold().FontColor("#00796B");
                        });
                    });
                });

                // 3. FOOTER (GHI CHÚ HỆ THỐNG - ĐÃ BỎ HOÀN TOÀN 'TRANG 1 / 1')
                page.Footer().Column(col =>
                {
                    col.Item().LineHorizontal(0.5f).LineColor(Colors.Grey.Lighten1);
                    col.Item().PaddingTop(4).AlignCenter().Text($"Hóa đơn điện tử có giá trị pháp lý theo quy định của Tổng cục Thuế và Bộ Y Tế. Trích xuất lưu trữ tại {displayStorageDir}.")
                        .FontSize(7.5f)
                        .Italic()
                        .FontColor(Colors.Grey.Darken2);
                });
            });
        }).GeneratePdf(targetFilePath);

        return targetFilePath;

        // Hàm phụ trợ tạo text span
        void textSpan(TextDescriptor text, string label, string value, bool boldValue)
        {
            text.Span(label).Bold().FontColor(Colors.Grey.Darken2);
            if (boldValue)
                text.Span(value).Bold().FontColor(Colors.Black);
            else
                text.Span(value).FontColor(Colors.Grey.Darken3);
        }
    }
}
