# ĐỒ ÁN TỐT NGHIỆP: HỆ THỐNG THƯƠNG MẠI ĐIỆN TỬ VÀ QUẢN LÝ SẢN PHẨM SỨC KHỎE ĐA NỀN TẢNG
> **Công nghệ bắt buộc:** Flutter (Dart) + SQLite Cục bộ (Local DB) + RESTful API C# .NET Core 10 / ASP.NET Core Web API + Microsoft SQL Server 2022.  
> **Trường:** Đại học Tài nguyên và Môi trường TP. Hồ Chí Minh — Khoa Công nghệ Thông tin.  
> **Giảng viên hướng dẫn:** TS. Dương Thị Thúy Nga  
> **Sinh viên thực hiện:** Nguyễn Thị Kim Hoa (MSSV: 0850080022 - Lớp: 08_ĐH_CNTT)  

---

## 1. Cấu trúc thư mục dự án

```
e:\Thư mục mới (3)\
├── backend_api/                 # Backend RESTful API viết bằng C# .NET Core (ASP.NET Core Web API)
│   ├── Controllers/            # AuthController, CategoriesController, ProductsController, CartController, OrdersController, PaymentsController, UsersController, RolesController, HealthProfileController
│   ├── Data/                   # AppDbContext (Entity Framework Core) & DbInitializer (Tự động Seed dữ liệu y tế & tài khoản mẫu)
│   ├── DTOs/                   # Data Transfer Objects cho Request / Response
│   ├── Models/                 # Entities: Roles, Users, Categories, Products, Orders, OrderDetails, CartItems, HealthProfiles
│   ├── Services/               # JwtService, FileStorageService (quản lý ảnh server), EmailService, VietQrService, VNPayService
│   ├── wwwroot/uploads/        # Thư mục lưu trữ hình ảnh vật lý danh mục và sản phẩm
│   ├── appsettings.json        # Cấu hình SQL Server ConnectionString, JWT Secret Key, VietQR, VNPay Sandbox
│   └── HealthCareApi.csproj    # Dự án .NET 9.0/10.0 C# 13
│
├── frontend_mobile/            # Ứng dụng di động đa nền tảng viết bằng Flutter (Dart)
│   ├── lib/
│   │   ├── config/             # ApiConstants, AppTheme (Teal/Medical UI Design System)
│   │   ├── data/
│   │   │   ├── local/          # DatabaseHelper: SQLite cục bộ lưu Session, Cache danh mục/sản phẩm, Giỏ hàng tạm
│   │   │   └── remote/         # ApiService: HTTP client, upload multipart form, token header
│   │   ├── models/             # UserModel, CategoryModel, ProductModel, CartItemModel, OrderModel, HealthProfileModel
│   │   ├── providers/          # AuthProvider, CategoryProvider, ProductProvider, CartProvider, OrderProvider, HealthProvider
│   │   ├── screens/
│   │   │   ├── auth/           # LoginScreen (kèm OAuth2 Gmail/Facebook/Zalo), RegisterScreen, ForgotPassword, ChangePassword
│   │   │   ├── home/           # HomeScreen, ProductDetailScreen, SearchScreen (Phân trang, Lọc, Sản phẩm liên quan)
│   │   │   ├── cart/           # CartScreen (Badge giỏ hàng), CheckoutScreen (Thanh toán đa kênh)
│   │   │   ├── order/          # OrderHistoryScreen (Tìm kiếm cá nhân), OrderDetailScreen, VietQR Modal, VNPay Webview
│   │   │   ├── health/         # HealthProfileScreen (Theo dõi BMI y tế, huyết áp, nhịp tim, tư vấn thực phẩm chức năng)
│   │   │   ├── admin/          # AdminDashboard, AdminCategories, AdminProducts, AdminOrders, AdminUsers
│   │   │   ├── profile/        # ProfileScreen (Hồ sơ người dùng, phân quyền Admin)
│   │   │   └── main_navigation_screen.dart # BottomNavigationBar 5 tab (Trang chủ, Tìm kiếm, Giỏ hàng, Sức khỏe, Tài khoản)
│   │   └── main.dart           # Khởi tạo SQLite FFI đa nền tảng, MultiProvider & MaterialApp
│   └── pubspec.yaml            # provider, http, sqflite, sqflite_common_ffi, cached_network_image, badges, image_picker, etc.
│
├── BaoCao_DoAnTotNghiep.docx   # BÁO CÁO ĐỒ ÁN TỐT NGHIỆP HOÀN CHỈNH ĐÚNG CHUẨN ĐẠI HỌC TÀI NGUYÊN VÀ MÔI TRƯỜNG TP.HCM
├── create_db.py                # Script Python tạo Database HealthCareEcomDB và 8 bảng dữ liệu SQL Server
├── test_integration.py         # Kịch bản kiểm thử tích hợp tự động toàn diện 100% các tiêu chí CEB
└── requirement.html            # Bản đặc tả yêu cầu gốc từ CEB (https://ceb.net.vn/flutter/requirement.html)
```

---

## 2. Bảng đối chiếu 6 nhóm chức năng (Đạt 100% Yêu cầu bắt buộc & Điểm cộng)

| Nhóm chức năng | Yêu cầu nghiệp vụ | Trạng thái thực hiện | Ghi chú kỹ thuật |
| :--- | :--- | :---: | :--- |
| **Nhóm 1: Xác thực & Phân quyền** | Đăng ký, Đăng nhập, Đổi mật khẩu, Logout, Quản lý Member, Quản lý Role, Phân quyền Admin / Member | **HOÀN THÀNH** | JWT Bearer, Claims Role, Mã hóa BCrypt |
| *(Điểm cộng)* | Xác thực Email qua OTP, Quên mật khẩu & cấp OTP, Đăng nhập OAuth2 Gmail, Facebook, Zalo | **HOÀN THÀNH** | Tích hợp luồng xác thực đa kênh |
| **Nhóm 2: Quản lý Danh mục (Admin)** | Hiển thị, Thêm, Sửa, Xóa danh mục; Kiểm tra bắt buộc ràng buộc danh mục đang chứa sản phẩm | **HOÀN THÀNH** | Chặn xóa 400 Bad Request nếu còn sản phẩm |
| *(Điểm cộng)* | Upload ảnh danh mục; đồng bộ xóa/cập nhật tệp ảnh vật lý trên server cho cả 3 thao tác | **HOÀN THÀNH** | FileStorageService tự động dọn sạch đĩa máy chủ |
| **Nhóm 3: Quản lý Sản phẩm (Admin)** | Hiển thị phân trang, Thêm kèm upload ảnh, Sửa tự động xóa ảnh cũ, Xóa phải xóa ảnh vật lý server | **HOÀN THÀNH** | Phân trang chuẩn PagedResult, dọn tệp cũ |
| *(Điểm cộng)* | Kiểm tra ràng buộc sản phẩm đã nằm trong đơn hàng hay chưa trước khi cho phép xóa | **HOÀN THÀNH** | Chặn xóa 400 Bad Request nếu có OrderDetails |
| **Nhóm 4: Hiển thị Trang chủ (Member)** | Danh mục sản phẩm, Sản phẩm mới nhất có phân trang, Lọc theo danh mục có phân trang, Tìm kiếm từ khóa có phân trang, Chi tiết sản phẩm | **HOÀN THÀNH** | Infinite scroll & Paging API |
| *(Điểm cộng)* | Hiển thị danh sách sản phẩm liên quan (cùng danh mục) có phân trang | **HOÀN THÀNH** | Endpoint `/api/products/{id}/related` |
| **Nhóm 5: Giỏ hàng & Đặt hàng (Member)** | Button thêm giỏ, Thêm sản phẩm, Badge số lượng trên icon giỏ hàng, Xem giỏ, Tăng/giảm số lượng, Xóa sản phẩm, Đặt hàng Checkout, Lịch sử chi tiết đơn hàng | **HOÀN THÀNH** | Badge Realtime, SQLite Temp Cart + Server Sync |
| *(Điểm cộng)* | Tìm kiếm đơn hàng của cá nhân; Tích hợp thanh toán online VietQR (Napas 247) và cổng VNPay Sandbox | **HOÀN THÀNH** | Tạo mã VietQR tự động & URL thanh toán SHA-512 |
| **Nhóm 6: Quản lý Đơn hàng (Admin)** | Hiển thị toàn bộ đơn hàng, Cập nhật trạng thái (Chờ xác nhận, Đang giao, Hoàn thành, Đã hủy) | **HOÀN THÀNH** | Quản lý vòng đời đơn hàng khép kín |
| *(Điểm cộng)* | Tìm kiếm đơn hàng theo mã/tên/SĐT, Lọc đơn hàng theo khoảng ngày (From Date - To Date) | **HOÀN THÀNH** | Bộ lọc ngày LINQ chính xác |
| **Phân hệ mở rộng y tế** | Quản lý Hồ sơ Sức khỏe Cá nhân & Thước đo chỉ số thể trạng y tế BMI, huyết áp, nhịp tim | **HOÀN THÀNH** | Phân loại thể trạng WHO & gợi ý sản phẩm phù hợp |

---

## 3. Hướng dẫn chạy hệ thống

### Bước 1: Chạy Backend REST API
Backend API hiện đang chạy trên máy tại cổng `http://localhost:5000` (hoặc khởi chạy thủ công):
```bash
cd backend_api
dotnet run
```
- Swagger UI tài liệu API: `http://localhost:5000/swagger`

### Bước 2: Chạy Mobile App Flutter
```bash
cd frontend_mobile
flutter pub get
flutter run -d windows    # Chạy trên Windows Desktop
# hoặc: flutter run -d chrome     # Chạy trên Web
# hoặc: flutter run -d android    # Chạy trên Máy ảo Android
```

### Bước 3: Tài khoản thử nghiệm
- **Tài khoản Quản trị viên (Admin):**
  - Tên đăng nhập: `admin`
  - Mật khẩu: `Admin@123`
  - Quyền hạn: Quản trị Danh mục, Quản trị Sản phẩm, Quản lý Đơn hàng, Phân quyền Member & Role.
- **Tài khoản Thành viên (Member):**
  - Tên đăng nhập: `nguyenvanan`
  - Mật khẩu: `User@123`
  - Quyền hạn: Mua sắm, Đặt hàng, Xem giỏ hàng, Thanh toán VietQR/VNPay, Quản lý hồ sơ sức khỏe BMI cá nhân.

---

## 4. Báo cáo Đồ án tốt nghiệp Word (`BaoCao_DoAnTotNghiep.docx`)
Tệp báo cáo tốt nghiệp đã được tạo và định dạng chuẩn chỉ theo đúng mẫu hướng dẫn của **Trường Đại học Tài nguyên và Môi trường TP.HCM - Khoa Công nghệ Thông tin**:
- Font Times New Roman, Size 13, Tiêu đề Size 16 In đậm.
- Canh lề chuẩn: Top 2.0 cm, Bottom 2.0 cm, Left 3.0 cm, Right 2.0 cm, Line Spacing 1.5 lines.
- Đầy đủ các trang: Trang bìa, Bìa trong, Lời cảm ơn, Lời cam đoan, Nhận xét GVHD, Nhận xét GVPB, Lịch làm việc theo tuần, Tóm tắt đồ án, Mục lục, Danh mục hình, Danh mục bảng, Ký hiệu viết tắt, Mở đầu, Chương 1, Chương 2, Chương 3, Bảng giải trình quy đổi điểm tương đương, Kết luận, Phụ lục và Danh mục tài liệu tham khảo IEEE.
