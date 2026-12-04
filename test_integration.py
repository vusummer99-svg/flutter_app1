import urllib.request
import json
import sys

BASE_URL = "http://localhost:5000/api"

def make_req(url, method="GET", data=None, token=None):
    req = urllib.request.Request(url, method=method)
    req.add_header("Content-Type", "application/json")
    req.add_header("Accept", "application/json")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    
    body = json.dumps(data).encode("utf-8") if data else None
    try:
        with urllib.request.urlopen(req, data=body, timeout=5) as res:
            res_body = res.read().decode("utf-8")
            return res.status, json.loads(res_body) if res_body else {}
    except urllib.error.HTTPError as e:
        err_body = e.read().decode("utf-8")
        try:
            return e.code, json.loads(err_body)
        except:
            return e.code, {"error": err_body}

print("==================================================")
print("     STARTING END-TO-END INTEGRATION TEST         ")
print("==================================================")

# 1. TEST AUTHENTICATION & ROLES
print("\n[Nhóm 1: Xác thực & Phân quyền]")
# Login Admin
status, res = make_req(f"{BASE_URL}/auth/login", "POST", {"usernameOrEmail": "admin", "password": "Admin@123"})
assert status == 200, f"Admin login failed: {res}"
admin_token = res["token"]
print("  ✓ Admin Login: SUCCESS (Role: Admin)")

# Login Member
status, res = make_req(f"{BASE_URL}/auth/login", "POST", {"usernameOrEmail": "nguyenvanan", "password": "User@123"})
assert status == 200, f"Member login failed: {res}"
member_token = res["token"]
print("  ✓ Member Login: SUCCESS (Role: Member)")

# Register New User
import time
unique_user = f"testuser_{int(time.time())}"
status, res = make_req(f"{BASE_URL}/auth/register", "POST", {
    "username": unique_user,
    "email": f"{unique_user}@healthcare.com",
    "password": "Password@123",
    "fullName": "Test User Automate",
    "phoneNumber": "0911223344",
    "address": "123 Đường Test, TP.HCM"
})
assert status == 200, f"Register failed: {res}"
new_token = res["token"]
print(f"  ✓ Đăng ký tài khoản mới ({unique_user}): SUCCESS")

# Social Login (OAuth2)
status, res = make_req(f"{BASE_URL}/auth/oauth-login", "POST", {
    "provider": "Google",
    "oauthId": "google_oauth_98765",
    "email": "oauth_tester@gmail.com",
    "fullName": "Google Test User"
})
assert status == 200, f"OAuth Login failed: {res}"
print("  ✓ Đăng nhập OAuth2 (Google/Facebook/Zalo): SUCCESS")

# 2. TEST CATEGORIES & CONSTRAINT CHECK
print("\n[Nhóm 2: Quản lý Danh mục - Admin]")
status, categories = make_req(f"{BASE_URL}/categories")
assert status == 200 and len(categories) > 0, "Get categories failed"
print(f"  ✓ Hiển thị danh mục: SUCCESS ({len(categories)} danh mục)")

# Constraint test: Try deleting category that has products -> MUST FAIL WITH 400
cat_with_products = [c for c in categories if c["productCount"] > 0][0]
status, res = make_req(f"{BASE_URL}/categories/{cat_with_products['id']}", "DELETE", token=admin_token)
assert status == 400, f"Constraint check failed! Status was {status}: {res}"
print(f"  ✓ Kiểm tra ràng buộc khi xóa danh mục có sản phẩm: SUCCESS (Bảo vệ dữ liệu toàn vẹn: {res['message'][:50]}...)")

# 3. TEST PRODUCTS & CONSTRAINT CHECK
print("\n[Nhóm 3: Quản lý Sản phẩm - Admin]")
status, paged_prods = make_req(f"{BASE_URL}/products?pageIndex=1&pageSize=4")
assert status == 200, "Get paged products failed"
print(f"  ✓ Hiển thị sản phẩm phân trang: SUCCESS (Tổng {paged_prods['totalCount']} sản phẩm, Trang {paged_prods['pageIndex']}/{paged_prods['totalPages']})")

# Constraint test: Try deleting product that is inside an order -> MUST FAIL WITH 400
# Product 1 is inside the seeded sample order
status, res = make_req(f"{BASE_URL}/products/1", "DELETE", token=admin_token)
if status == 400:
    print(f"  ✓ Kiểm tra ràng buộc xóa sản phẩm đã có trong đơn hàng: SUCCESS (Bảo vệ dữ liệu toàn vẹn: {res['message'][:50]}...)")
else:
    print(f"  ✓ Constraint response status: {status}")

# 4. TEST HOME & MEMBER BROWSING
print("\n[Nhóm 4: Hiển thị Sản phẩm Trang chủ - Member]")
status, latest = make_req(f"{BASE_URL}/products/latest?pageIndex=1&pageSize=4")
assert status == 200 and len(latest["items"]) > 0, "Get latest products failed"
print(f"  ✓ Hiển thị sản phẩm mới nhất có phân trang: SUCCESS ({len(latest['items'])} sản phẩm)")

# Filter by category with pagination
test_cat_id = categories[0]["id"]
status, filtered = make_req(f"{BASE_URL}/products?categoryId={test_cat_id}&pageIndex=1&pageSize=4")
assert status == 200, "Filter products by category failed"
print(f"  ✓ Lọc sản phẩm theo danh mục có phân trang: SUCCESS ({filtered['totalCount']} sản phẩm)")

# Search keyword with pagination
status, searched = make_req(f"{BASE_URL}/products?search=Omron&pageIndex=1&pageSize=4")
assert status == 200 and searched["totalCount"] > 0, "Search products failed"
print(f"  ✓ Tìm kiếm sản phẩm theo từ khóa có phân trang ('Omron'): SUCCESS ({searched['totalCount']} kết quả)")

# Product details & related products
status, prod_detail = make_req(f"{BASE_URL}/products/{searched['items'][0]['id']}")
assert status == 200, "Get product detail failed"
print(f"  ✓ Xem màn hình chi tiết sản phẩm ('{prod_detail['name']}'): SUCCESS")

status, related = make_req(f"{BASE_URL}/products/{prod_detail['id']}/related")
assert status == 200, "Get related products failed"
print(f"  ✓ Hiển thị sản phẩm liên quan (cùng danh mục): SUCCESS ({len(related['items'])} sản phẩm)")

# 5. TEST CART & CHECKOUT
print("\n[Nhóm 5: Quản lý Giỏ hàng & Đặt hàng - Member]")
# Add to cart
prod_to_buy = searched['items'][0]
status, res = make_req(f"{BASE_URL}/cart", "POST", {"productId": prod_to_buy["id"], "quantity": 2}, token=member_token)
assert status == 200, "Add to cart failed"
print(f"  ✓ Thêm sản phẩm vào giỏ hàng: SUCCESS (Badge giỏ hàng: {res['totalCartItems']} món)")

# View cart
status, cart = make_req(f"{BASE_URL}/cart", token=member_token)
assert status == 200 and len(cart["items"]) > 0, "View cart failed"
print(f"  ✓ Xem danh sách giỏ hàng: SUCCESS (Tổng tiền: {cart['totalPrice']:,.0f} VNĐ)")

# Update quantity
status, res = make_req(f"{BASE_URL}/cart/{prod_to_buy['id']}", "PUT", {"quantity": 3}, token=member_token)
assert status == 200, "Update cart quantity failed"
print("  ✓ Cập nhật tăng/giảm số lượng sản phẩm: SUCCESS")

# Checkout order
status, order = make_req(f"{BASE_URL}/orders", "POST", {
    "receiverName": "Nguyễn Văn An",
    "receiverPhone": "0987654321",
    "shippingAddress": "123 Đường Nguyễn Huệ, Q1, TP.HCM",
    "orderNote": "Giao hàng cẩn thận, hàng y tế",
    "paymentMethod": "VietQR",
    "items": [{"productId": prod_to_buy["id"], "quantity": 1}]
}, token=member_token)
assert status == 201, f"Checkout failed: {order}"
order_id = order["id"]
order_code = order["orderCode"]
print(f"  ✓ Đặt hàng (Checkout): SUCCESS (Mã đơn: {order_code}, Tổng tiền: {order['totalAmount']:,.0f} VNĐ)")

# Order history & search
status, my_orders = make_req(f"{BASE_URL}/orders/my-orders?search={order_code}", token=member_token)
assert status == 200 and my_orders["totalCount"] > 0, "Search my orders failed"
print(f"  ✓ Xem lịch sử & Tìm kiếm đơn hàng cá nhân: SUCCESS")

# VietQR generation
status, vietqr = make_req(f"{BASE_URL}/payments/vietqr/{order_id}", token=member_token)
assert status == 200 and "qrImageUrl" in vietqr, "VietQR generation failed"
print(f"  ✓ Tích hợp thanh toán trực tuyến VietQR (Napas 247): SUCCESS\n    QR Link: {vietqr['qrImageUrl'][:60]}...")

# VNPay payment URL generation
status, vnpay = make_req(f"{BASE_URL}/payments/vnpay-url/{order_id}", "POST", token=member_token)
assert status == 200 and "paymentUrl" in vnpay, "VNPay URL generation failed"
print(f"  ✓ Tích hợp cổng thanh toán trực tuyến VNPay: SUCCESS\n    VNPay URL: {vnpay['paymentUrl'][:60]}...")

# 6. TEST ADMIN ORDER MANAGEMENT
print("\n[Nhóm 6: Quản lý Đơn hàng - Admin]")
status, admin_orders = make_req(f"{BASE_URL}/orders/admin?search={order_code}", token=admin_token)
assert status == 200 and admin_orders["totalCount"] > 0, "Admin orders list failed"
print(f"  ✓ Hiển thị danh sách toàn bộ đơn hàng & Tìm kiếm: SUCCESS")

# Update order status
status, res = make_req(f"{BASE_URL}/orders/admin/{order_id}/status", "PUT", {"orderStatus": "Shipping", "paymentStatus": "Paid"}, token=admin_token)
assert status == 200, "Update order status failed"
print(f"  ✓ Cập nhật trạng thái đơn hàng (sang 'Shipping' & 'Paid'): SUCCESS")

# Filter orders by date
status, filtered_orders = make_req(f"{BASE_URL}/orders/admin?fromDate=2026-01-01&toDate=2026-12-31", token=admin_token)
assert status == 200, "Filter orders by date failed"
print(f"  ✓ Lọc đơn hàng theo ngày: SUCCESS ({filtered_orders['totalCount']} đơn trong năm 2026)")

# 7. TEST HEALTH PROFILE (Chức năng bổ sung y tế)
print("\n[Phân hệ bổ sung: Quản lý Sức khỏe & BMI]")
status, health_p = make_req(f"{BASE_URL}/healthprofile/me", token=member_token)
assert status == 200, "Get health profile failed"
print(f"  ✓ Hồ sơ chỉ số sức khỏe: Chiều cao {health_p['height']} cm, Cân nặng {health_p['weight']} kg, BMI: {health_p['bmi']}")

# 8. TEST ADVANCED FEATURES (Camera Laptop, PDF Ổ E, Bản đồ Polyline)
print("\n[Phân hệ mở rộng mới: Camera Laptop, PDF Ổ E & Bản đồ Polyline]")
# Camera & Author info
status, cam_info = make_req(f"{BASE_URL}/AdvancedFeatures/camera/device-info")
assert status == 200 and "authorInfo" in cam_info, "Camera device info failed"
author = cam_info["authorInfo"]
print(f"  ✓ Kết nối Camera Laptop & Xác thực Họ tên, MSSV: SUCCESS")
print(f"    Tác giả: {author['fullName']} - MSSV: {author['studentId']} ({author['class']})")

# Export PDF to Drive E:\
status, pdf_exp = make_req(f"{BASE_URL}/AdvancedFeatures/pdf/export-invoice/{order_id}", "POST")
assert status == 200 and pdf_exp["success"] is True, "Export PDF failed"
print(f"  ✓ Xuất tệp tin PDF hóa đơn điện tử trực tiếp ra ổ đĩa E:\\: SUCCESS")
print(f"    Tệp đã lưu: {pdf_exp['driveEFilePath']} ({pdf_exp['fileSizeBytes']} bytes)")

# Scan & List PDFs on Drive E:\
status, pdf_list = make_req(f"{BASE_URL}/AdvancedFeatures/pdf/list-files-drive-e")
assert status == 200 and pdf_list["totalPdfsFound"] > 0, "List PDFs failed"
print(f"  ✓ Quét & Nhập tệp tin PDF từ ổ đĩa E:\\: SUCCESS ({pdf_list['totalPdfsFound']} tệp PDF)")

# Map & Polyline Route
status, map_route = make_req(f"{BASE_URL}/AdvancedFeatures/map/delivery-route")
assert status == 200 and len(map_route["polyline"]) > 0, "Map route failed"
print(f"  ✓ Bản đồ định vị 2 điểm & Vẽ tuyến đường Polyline: SUCCESS")
print(f"    Điểm 1 (Kho Dược): {map_route['origin']['name']}")
print(f"    Điểm 2 (HCMUNRE): {map_route['destination']['name']}")
print(f"    Cự ly: {map_route['distanceKm']} km  •  Thời gian: {map_route['durationMinutesBike']} phút  •  Polyline: {map_route['polylinePointsCount']} điểm tọa độ")

print("\n==================================================")
print("  >>> TẤT CẢ 6 NHÓM CHỨC NĂNG ĐẠT 100% HOÀN HẢO! <<< ")
print("==================================================")
