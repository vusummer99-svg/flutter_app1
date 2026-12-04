using HealthCareApi.Models;
using Microsoft.EntityFrameworkCore;

namespace HealthCareApi.Data;

public static class DbInitializer
{
    public static async Task SeedAsync(AppDbContext context)
    {
        await context.Database.EnsureCreatedAsync();

        // 1. Seed Roles
        if (!await context.Roles.AnyAsync())
        {
            var adminRole = new Role { Name = "Admin", Description = "Quản trị viên toàn quyền hệ thống" };
            var memberRole = new Role { Name = "Member", Description = "Khách hàng thành viên mua sắm" };
            context.Roles.AddRange(adminRole, memberRole);
            await context.SaveChangesAsync();
        }

        var adminRoleId = (await context.Roles.FirstAsync(r => r.Name == "Admin")).Id;
        var memberRoleId = (await context.Roles.FirstAsync(r => r.Name == "Member")).Id;

        // 2. Seed Users
        if (!await context.Users.AnyAsync())
        {
            var adminUser = new User
            {
                Username = "admin",
                Email = "admin@healthcare.com",
                PasswordHash = BCrypt.Net.BCrypt.HashPassword("Admin@123"),
                FullName = "Quản Trị Viên Hệ Thống",
                PhoneNumber = "0901234567",
                Address = "Quận 1, TP. Hồ Chí Minh",
                AvatarUrl = "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150",
                RoleId = adminRoleId,
                IsEmailVerified = true,
                IsActive = true,
                CreatedAt = DateTime.UtcNow
            };

            var memberUser1 = new User
            {
                Username = "nguyenvanan",
                Email = "an.nguyen@gmail.com",
                PasswordHash = BCrypt.Net.BCrypt.HashPassword("User@123"),
                FullName = "Nguyễn Văn An",
                PhoneNumber = "0987654321",
                Address = "Số 123 Đường Nguyễn Huệ, Phường Bến Nghé, Quận 1, TP.HCM",
                AvatarUrl = "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150",
                RoleId = memberRoleId,
                IsEmailVerified = true,
                IsActive = true,
                CreatedAt = DateTime.UtcNow
            };

            var memberUser2 = new User
            {
                Username = "tranthimai",
                Email = "mai.tran@gmail.com",
                PasswordHash = BCrypt.Net.BCrypt.HashPassword("User@123"),
                FullName = "Trần Thị Mai",
                PhoneNumber = "0912345678",
                Address = "Số 45 Đường Lê Lợi, Quận Hải Châu, TP. Đà Nẵng",
                AvatarUrl = "https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150",
                RoleId = memberRoleId,
                IsEmailVerified = true,
                IsActive = true,
                CreatedAt = DateTime.UtcNow
            };

            context.Users.AddRange(adminUser, memberUser1, memberUser2);
            await context.SaveChangesAsync();

            // Seed HealthProfile for member 1
            context.HealthProfiles.Add(new HealthProfile
            {
                UserId = memberUser1.Id,
                Height = 172.5m,
                Weight = 68.0m,
                Bmi = 22.8m,
                BloodType = "O",
                BloodPressure = "120/80",
                HeartRate = 74,
                HealthNotes = "Thể trạng bình thường, huyết áp ổn định. Nên duy trì bổ sung Vitamin C và Omega 3.",
                UpdatedAt = DateTime.UtcNow
            });
            await context.SaveChangesAsync();
        }

        // 3. Seed Categories
        if (!await context.Categories.AnyAsync())
        {
            var categories = new List<Category>
            {
                new()
                {
                    Name = "Thực phẩm chức năng & Vitamin",
                    Description = "Bổ sung vi chất, tăng cường đề kháng, hỗ trợ xương khớp, tim mạch và não bộ.",
                    ImageUrl = "https://images.unsplash.com/photo-1584308666744-24d5c474f2ae?w=500",
                    DisplayOrder = 1,
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Thiết bị y tế gia đình",
                    Description = "Máy đo huyết áp, nhiệt kế điện tử hồng ngoại, máy đo đường huyết, máy tạo oxy.",
                    ImageUrl = "https://images.unsplash.com/photo-1584017911766-d451b3d0e843?w=500",
                    DisplayOrder = 2,
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Dược phẩm & Thuốc OTC",
                    Description = "Thuốc giảm đau, hạ sốt, dị ứng, men vi sinh, siro ho từ thảo dược thiên nhiên.",
                    ImageUrl = "https://images.unsplash.com/photo-1471864190281-a93a3070b6de?w=500",
                    DisplayOrder = 3,
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Vật tư & Sơ cứu y tế",
                    Description = "Băng gạc tiệt trùng, cồn sát khuẩn 70 độ, hộp sơ cứu mini, găng tay y tế.",
                    ImageUrl = "https://images.unsplash.com/photo-1603398938378-e54eab446dde?w=500",
                    DisplayOrder = 4,
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Chăm sóc cá nhân & Vệ sinh",
                    Description = "Nước muối sinh lý, dung dịch súc họng kháng khuẩn, gel rửa tay sát khuẩn nhanh.",
                    ImageUrl = "https://images.unsplash.com/photo-1583947215259-38e31be8751f?w=500",
                    DisplayOrder = 5,
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                }
            };
            context.Categories.AddRange(categories);
            await context.SaveChangesAsync();
        }

        // 4. Seed Products
        if (!await context.Products.AnyAsync())
        {
            var cat1 = await context.Categories.FirstAsync(c => c.Name.Contains("Thực phẩm chức năng"));
            var cat2 = await context.Categories.FirstAsync(c => c.Name.Contains("Thiết bị y tế"));
            var cat3 = await context.Categories.FirstAsync(c => c.Name.Contains("Dược phẩm"));
            var cat4 = await context.Categories.FirstAsync(c => c.Name.Contains("Vật tư"));
            var cat5 = await context.Categories.FirstAsync(c => c.Name.Contains("Chăm sóc cá nhân"));

            var products = new List<Product>
            {
                // Category 1
                new()
                {
                    Name = "Viên uống Dầu cá Omega 3 Fish Oil 1000mg",
                    Description = "Bổ sung EPA và DHA giúp bảo vệ tim mạch, tăng cường thị lực và cải thiện chức năng não bộ.",
                    Price = 320000,
                    OriginalPrice = 380000,
                    StockQuantity = 120,
                    ImageUrl = "https://images.unsplash.com/photo-1577401239170-897942555fb3?w=500",
                    CategoryId = cat1.Id,
                    Manufacturer = "Blackmores Australia",
                    Unit = "Lọ 200 viên",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Viên sủi bổ sung Vitamin C 1000mg Berocca Zinc",
                    Description = "Bổ sung vitamin nhóm B, Vitamin C và Kẽm giúp phục hồi thể lực nhanh chóng và giảm mệt mỏi.",
                    Price = 145000,
                    OriginalPrice = 160000,
                    StockQuantity = 85,
                    ImageUrl = "https://images.unsplash.com/photo-1550572017-ed200f5e6343?w=500",
                    CategoryId = cat1.Id,
                    Manufacturer = "Bayer Đức",
                    Unit = "Tuýp 10 viên",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Canxi Hữu Cơ D3 K2 Ostelin Calcium",
                    Description = "Giúp hấp thu tối đa canxi vào xương, ngăn ngừa loãng xương cho người lớn tuổi và phụ nữ mang thai.",
                    Price = 380000,
                    OriginalPrice = 420000,
                    StockQuantity = 60,
                    ImageUrl = "https://images.unsplash.com/photo-1584308666744-24d5c474f2ae?w=500",
                    CategoryId = cat1.Id,
                    Manufacturer = "Ostelin Úc",
                    Unit = "Hộp 130 viên",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },

                // Category 2
                new()
                {
                    Name = "Máy đo huyết áp bắp tay tự động Omron HEM-7121",
                    Description = "Công nghệ cảm biến Intellisense đo nhanh chóng, độ chính xác cao đạt chuẩn y tế thế giới.",
                    Price = 850000,
                    OriginalPrice = 990000,
                    StockQuantity = 35,
                    ImageUrl = "https://images.unsplash.com/photo-1584017911766-d451b3d0e843?w=500",
                    CategoryId = cat2.Id,
                    Manufacturer = "Omron Nhật Bản",
                    Unit = "Chiếc",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Nhiệt kế điện tử hồng ngoại đo trán Microlife FR1MF1",
                    Description = "Đo không tiếp xúc trong 1 giây, màn hình LCD đổi màu cảnh báo sốt, phù hợp cho trẻ em và người già.",
                    Price = 690000,
                    OriginalPrice = 750000,
                    StockQuantity = 45,
                    ImageUrl = "https://images.unsplash.com/photo-1584634731339-252c581abfc5?w=500",
                    CategoryId = cat2.Id,
                    Manufacturer = "Microlife Thụy Sĩ",
                    Unit = "Chiếc",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Máy đo nồng độ oxy trong máu SpO2 Contec CMS50D",
                    Description = "Đo chính xác chỉ số SpO2 và nhịp tim qua đầu ngón tay chỉ sau 5 giây.",
                    Price = 280000,
                    OriginalPrice = 350000,
                    StockQuantity = 90,
                    ImageUrl = "https://images.unsplash.com/photo-1579684385127-1ef15d508118?w=500",
                    CategoryId = cat2.Id,
                    Manufacturer = "Contec Medical",
                    Unit = "Chiếc",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },

                // Category 3
                new()
                {
                    Name = "Viên uống giảm đau hạ sốt Paracetamol 500mg Panadol Extra",
                    Description = "Giảm nhanh các cơn đau đầu, đau cơ, sốt do cảm cúm, không gây kích ứng dạ dày.",
                    Price = 120000,
                    OriginalPrice = 135000,
                    StockQuantity = 200,
                    ImageUrl = "https://images.unsplash.com/photo-1471864190281-a93a3070b6de?w=500",
                    CategoryId = cat3.Id,
                    Manufacturer = "GSK GlaxoSmithKline",
                    Unit = "Hộp 15 vỉ x 12 viên",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Siro ho thảo dược thiên nhiên Prospan",
                    Description = "Chiết xuất lá thường xuân đặc trị ho khan, ho có đờm, an toàn cho cả trẻ sơ sinh và người lớn.",
                    Price = 130000,
                    OriginalPrice = 145000,
                    StockQuantity = 75,
                    ImageUrl = "https://images.unsplash.com/photo-1584362917165-526a968579e8?w=500",
                    CategoryId = cat3.Id,
                    Manufacturer = "Engelhard Đức",
                    Unit = "Chai 100ml",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },

                // Category 4
                new()
                {
                    Name = "Hộp sơ cứu y tế gia đình đa năng 28 món First Aid Kit",
                    Description = "Trang bị đầy đủ băng gạc, bông, cồn, kéo y tế, gạc tiệt trùng cho các tình huống khẩn cấp tại nhà.",
                    Price = 250000,
                    OriginalPrice = 290000,
                    StockQuantity = 50,
                    ImageUrl = "https://images.unsplash.com/photo-1603398938378-e54eab446dde?w=500",
                    CategoryId = cat4.Id,
                    Manufacturer = "MediCare Việt Nam",
                    Unit = "Hộp",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },
                new()
                {
                    Name = "Cồn y tế 70 độ sát khuẩn tiệt trùng Vĩnh Phúc 500ml",
                    Description = "Khử trùng bề mặt dụng cụ, sát trùng vết thương hở ngoài da, ngăn ngừa nhiễm khuẩn.",
                    Price = 35000,
                    OriginalPrice = 40000,
                    StockQuantity = 150,
                    ImageUrl = "https://images.unsplash.com/photo-1584744982491-665216d95f8b?w=500",
                    CategoryId = cat4.Id,
                    Manufacturer = "Vĩnh Phúc Pharma",
                    Unit = "Chai 500ml",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                },

                // Category 5
                new()
                {
                    Name = "Nước súc họng kháng khuẩn Betadine Gargle 125ml",
                    Description = "Chứa Povidone-Iodine 1% diệt khuẩn họng, phòng ngừa viêm nhiễm đường hô hấp trên.",
                    Price = 85000,
                    OriginalPrice = 95000,
                    StockQuantity = 110,
                    ImageUrl = "https://images.unsplash.com/photo-1583947215259-38e31be8751f?w=500",
                    CategoryId = cat5.Id,
                    Manufacturer = "Mundipharma",
                    Unit = "Chai 125ml",
                    IsActive = true,
                    CreatedAt = DateTime.UtcNow
                }
            };

            context.Products.AddRange(products);
            await context.SaveChangesAsync();
        }

        // 5. Seed Sample Orders
        if (!await context.Orders.AnyAsync())
        {
            var user = await context.Users.FirstAsync(u => u.Username == "nguyenvanan");
            var prod1 = await context.Products.FirstAsync(p => p.Name.Contains("Omron"));
            var prod2 = await context.Products.FirstAsync(p => p.Name.Contains("Omega 3"));

            var order = new Order
            {
                OrderCode = "ORD-20261125-0001",
                UserId = user.Id,
                ReceiverName = user.FullName,
                ReceiverPhone = user.PhoneNumber ?? "0987654321",
                ShippingAddress = user.Address ?? "Số 123 Đường Nguyễn Huệ, Q1, TP.HCM",
                OrderNote = "Giao hàng giờ hành chính, gọi trước khi giao",
                TotalAmount = prod1.Price + prod2.Price,
                PaymentMethod = "VietQR",
                PaymentStatus = "Paid",
                OrderStatus = "Shipping",
                CreatedAt = DateTime.UtcNow.AddHours(-12)
            };

            context.Orders.Add(order);
            await context.SaveChangesAsync();

            context.OrderDetails.AddRange(
                new OrderDetail
                {
                    OrderId = order.Id,
                    ProductId = prod1.Id,
                    ProductName = prod1.Name,
                    ProductImage = prod1.ImageUrl,
                    UnitPrice = prod1.Price,
                    Quantity = 1,
                    TotalPrice = prod1.Price
                },
                new OrderDetail
                {
                    OrderId = order.Id,
                    ProductId = prod2.Id,
                    ProductName = prod2.Name,
                    ProductImage = prod2.ImageUrl,
                    UnitPrice = prod2.Price,
                    Quantity = 1,
                    TotalPrice = prod2.Price
                }
            );
            await context.SaveChangesAsync();
        }
    }
}
