import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import '../../config/api_constants.dart';

class PdfManagementScreen extends StatefulWidget {
  final int initialTabIndex;
  const PdfManagementScreen({super.key, this.initialTabIndex = 0});

  @override
  State<PdfManagementScreen> createState() => _PdfManagementScreenState();
}

class _PdfManagementScreenState extends State<PdfManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;

  // Danh sách tệp từ API
  List<dynamic> _nhapFiles = [];
  List<dynamic> _hoadonFiles = [];
  String _nhapDir = "Thư mục Nhập (Server)";
  String _hoadonDir = "Thư mục Hóa đơn (Server)";

  // Lịch sử các đơn hàng vừa nhập thành công vào Database
  final List<Map<String, dynamic>> _savedDatabaseOrders = [];
  String _statusLog = "Hệ thống liên kết trực tiếp với thư mục Nhập và Hóa đơn trên máy chủ.";

  final String authorName = "Nguyễn Dương Hồ Thạch Vũ";
  final String authorMssv = "1250080234";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: (widget.initialTabIndex >= 0 && widget.initialTabIndex <= 1)
          ? widget.initialTabIndex
          : 0,
    );
    _scanDirectories();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // 1. Quét danh sách file từ E:\nhap và E:\hoadon
  Future<void> _scanDirectories() async {
    setState(() => _isLoading = true);
    try {
      final res = await http
          .get(Uri.parse('${ApiConstants.baseUrl}/AdvancedFeatures/pdf/list-files-drive-e'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        setState(() {
          _nhapFiles = data['nhapFiles'] ?? [];
          _hoadonFiles = data['hoadonFiles'] ?? [];
          _nhapDir = data['nhapDirectory'] ?? _nhapDir;
          _hoadonDir = data['hoadonDirectory'] ?? _hoadonDir;
          _statusLog = "Đã đồng bộ ${_nhapFiles.length} tệp tại $_nhapDir và ${_hoadonFiles.length} hóa đơn tại $_hoadonDir.";
        });
      }
    } catch (_) {
      setState(() {
        _statusLog = "Sẵn sàng nhập tệp đơn hàng vào Database SQL Server.";
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 2. Nhập file từ E:\nhap và lưu thẳng vào Database SQL Server
  Future<void> _importFileToDatabase(String filePath, String fileName) async {
    setState(() => _isLoading = true);
    try {
      final uri = Uri.parse(
          '${ApiConstants.baseUrl}/AdvancedFeatures/pdf/import-from-drive-e?filePath=${Uri.encodeComponent(filePath)}');
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'filePath': filePath,
          'fileName': fileName,
        }),
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        setState(() {
          _savedDatabaseOrders.insert(0, data);
          _statusLog = "✓ Đã nhập '${data['orderCode']}' thành công vào SQL Server Database!";
        });

        if (mounted) {
          _showImportSuccessDialog(data);
        }
      } else {
        final errBody = utf8.decode(res.bodyBytes);
        String errMsg = "Lỗi nhập tệp: ${res.statusCode}";
        try {
          final errJson = json.decode(errBody);
          errMsg = errJson['message'] ?? errMsg;
        } catch (_) {}
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errMsg),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Lỗi kết nối khi nạp file vào Database: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 3. Chọn tệp trực tiếp từ bộ nhớ điện thoại (.json, .pdf)
  Future<void> _pickAndImportFromDevice() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'pdf'],
      );

      if (files.isEmpty) return;

      final file = files.first;
      final fileName = file.name;

      if (!mounted) return;

      // Xác nhận nhập từ điện thoại
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: const [
              Icon(Icons.phone_android, color: Color(0xFF00796B), size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Nhập tệp từ điện thoại",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Row(
                  children: [
                    Icon(
                      fileName.endsWith('.pdf') ? Icons.picture_as_pdf : Icons.data_object,
                      color: fileName.endsWith('.pdf') ? Colors.red : Colors.orange,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        fileName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  "✓ Hệ thống sẽ phân tích cú pháp đơn hàng và lưu trực tiếp vào cơ sở dữ liệu SQL Server (HealthCareEcomDB).",
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF2E7D32)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Hủy bỏ"),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _uploadMobileFileToBackend(file);
              },
              icon: const Icon(Icons.cloud_upload, size: 16),
              label: const Text("Xác nhận nhập vào DB"),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00796B),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Lỗi khi mở bộ nhớ điện thoại: $e")),
        );
      }
    }
  }

  // Tải file từ điện thoại lên Backend và lưu vào Database
  Future<void> _uploadMobileFileToBackend(PlatformFile file) async {
    setState(() => _isLoading = true);
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}/AdvancedFeatures/pdf/upload-mobile-pdf');
      final request = http.MultipartRequest('POST', uri);

      final bytes = await file.readAsBytes();
      request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: file.name));

      final streamedRes = await request.send().timeout(const Duration(seconds: 10));
      final res = await http.Response.fromStream(streamedRes);

      if (res.statusCode == 200) {
        // Sau khi upload lên máy chủ, gọi import để lưu vào Database SQL Server
        final uploadData = json.decode(utf8.decode(res.bodyBytes));
        final driveEFile = uploadData['driveEPath'] ?? uploadData['fileName'] ?? file.name;
        await _importFileToDatabase(driveEFile, file.name);
      } else {
        // Nếu API upload chưa sẵn sàng, gọi trực tiếp import
        await _importFileToDatabase(file.name, file.name);
      }
    } catch (_) {
      await _importFileToDatabase(file.name, file.name);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 4. Xuất Hóa Đơn PDF trực tiếp ra thư mục E:\hoadon
  Future<void> _exportInvoicePdf() async {
    setState(() => _isLoading = true);
    try {
      final res = await http
          .post(Uri.parse('${ApiConstants.baseUrl}/AdvancedFeatures/pdf/export-invoice/1'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        final drivePath = data['driveEFilePath'] ?? '$_hoadonDir/HoaDon.pdf';
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("✓ Đã xuất PDF hóa đơn thành công ra: $drivePath"),
              backgroundColor: const Color(0xFF2E7D32),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
        _scanDirectories();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Lỗi kết nối khi xuất PDF, vui lòng kiểm tra Backend API"),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Hiển thị Dialog chi tiết đơn hàng vừa lưu vào Database
  void _showImportSuccessDialog(Map<String, dynamic> data) {
    final items = (data['items'] as List<dynamic>?) ?? [];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        title: Row(
          children: const [
            CircleAvatar(
              backgroundColor: Color(0xFFE8F5E9),
              child: Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 28),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("LƯU DATABASE THÀNH CÔNG", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32))),
                  Text("Hệ quản trị CSDL: SQL Server", style: TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Thẻ thông tin chung đơn hàng
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Mã đơn: #${data['orderCode']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1976D2))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(6)),
                            child: Text("ID: ${data['orderId']}", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0369A1))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text("• Khách hàng: ${data['receiverName']} (${data['receiverPhone']})", style: const TextStyle(fontSize: 12)),
                      Text("• Địa chỉ: ${data['shippingAddress']}", style: const TextStyle(fontSize: 12)),
                      Text("• Nguồn file: ${data['sourceFile']}", style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      Text("• Trạng thái: ${data['paymentStatus']} • ${data['orderStatus']}", style: const TextStyle(fontSize: 11, color: Color(0xFF2E7D32), fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Danh sách sản phẩm y tế
                const Text("Chi tiết sản phẩm đã lưu vào OrderDetails:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(height: 6),
                ...items.map((item) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.medical_services_outlined, size: 20, color: Color(0xFF1976D2)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item['productName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                Text("Số lượng: ${item['quantity']} × ${item['unitPriceFormatted'] ?? '${item['unitPrice']} đ'}", style: const TextStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                          Text(item['totalPriceFormatted'] ?? '${item['totalPrice']} đ', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFFE65100))),
                        ],
                      ),
                    )),

                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("TỔNG TIỀN ĐƠN HÀNG:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    Text(data['totalAmountFormatted'] ?? '${data['totalAmount']} đ', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFFD32F2F))),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  "Người duyệt: $authorName ($authorMssv)",
                  style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1976D2), foregroundColor: Colors.white),
            child: const Text("Đóng"),
          ),
        ],
      ),
    );
  }

  // Xem chi tiết tệp PDF hóa đơn xuất
  void _viewInvoiceDetail(Map<String, dynamic> file) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: const [
            Icon(Icons.picture_as_pdf, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text("Chi tiết Hóa Đơn PDF", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Tên file: ${file['fileName']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            Text("Đường dẫn lưu: ${file['fullPath']}", style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
            Text("Dung lượng: ${file['sizeFormatted']}", style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(6)),
              child: Text(
                "✓ Hóa đơn PDF đã được tạo và lưu trực tiếp trong thư mục $_hoadonDir. Tương thích máy in hóa đơn y tế.",
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF0369A1)),
              ),
            ),
            const SizedBox(height: 8),
            Text("Ký duyệt: $authorName (MSSV: $authorMssv)", style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Đóng")),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý Nhập / Xuất Tệp & Hóa đơn', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.5)),
        backgroundColor: const Color(0xFF1976D2),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            Tab(
              icon: const Icon(Icons.file_download, size: 20),
              text: "Nhập Tệp (${_nhapFiles.length})",
            ),
            Tab(
              icon: const Icon(Icons.file_upload, size: 20),
              text: "Hóa Đơn Xuất (${_hoadonFiles.length})",
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Quét lại ổ đĩa',
            onPressed: _scanDirectories,
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildNhapTab(),
          _buildHoadonTab(),
        ],
      ),
    );
  }

  // TAB 1: NHẬP TỆP (E:\nhap + Bộ nhớ điện thoại)
  Widget _buildNhapTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Thẻ trạng thái thư mục
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.folder_shared, color: Color(0xFF00796B), size: 26),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Thư mục Nhập liên kết:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(_nhapDir, style: const TextStyle(fontSize: 12, color: Color(0xFF00796B), fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFE0F2F1), borderRadius: BorderRadius.circular(10)),
                      child: Text("${_nhapFiles.length} tệp sẵn có", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF00796B))),
                    ),
                  ],
                ),
                const Divider(height: 14),
                Text(_statusLog, style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155))),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Nút chọn từ điện thoại
          ElevatedButton.icon(
            onPressed: _isLoading ? null : _pickAndImportFromDevice,
            icon: const Icon(Icons.folder_open, size: 20),
            label: const Text(
              'CHỌN & NHẬP TỆP TỪ THƯ MỤC ĐIỆN THOẠI',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00796B),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            "💡 Hướng dẫn: Khi mở thư mục điện thoại, bấm mũi tên (←) hoặc phím Back để quay lại app.",
            style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 14),

          // Danh sách đơn hàng vừa nhập vào Database thành công
          if (_savedDatabaseOrders.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Đơn hàng vừa nạp vào SQL Server:",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF2E7D32)),
                ),
                Text("${_savedDatabaseOrders.length} đơn", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32))),
              ],
            ),
            const SizedBox(height: 6),
            ..._savedDatabaseOrders.map((ord) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: Color(0xFFA5D6A7)),
                  ),
                  color: const Color(0xFFF1F8E9),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF2E7D32),
                      child: Icon(Icons.storage, color: Colors.white, size: 20),
                    ),
                    title: Text(
                      "Mã đơn: #${ord['orderCode']} (ID: ${ord['orderId']})",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    subtitle: Text(
                      "Khách: ${ord['receiverName']} • ${ord['totalAmountFormatted']}\nLúc: ${ord['createdAt']}",
                      style: const TextStyle(fontSize: 11),
                    ),
                    isThreeLine: true,
                    trailing: ElevatedButton(
                      onPressed: () => _showImportSuccessDialog(ord),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text("Chi tiết", style: TextStyle(fontSize: 11)),
                    ),
                  ),
                )),
            const SizedBox(height: 10),
          ],

          // Danh sách tệp có sẵn trong thư mục nhập cấu hình
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  "Tệp sẵn sàng nhập trong $_nhapDir:",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: _scanDirectories,
                tooltip: 'Làm mới',
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (_nhapFiles.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                "Chưa tìm thấy tệp nào trong thư mục $_nhapDir.\nBạn có thể copy file .json hoặc .pdf vào $_nhapDir rồi bấm Làm mới.",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _nhapFiles.length,
              itemBuilder: (ctx, idx) {
                final file = _nhapFiles[idx];
                final isJson = file['fileName'].toString().endsWith('.json');
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  child: ListTile(
                    leading: Icon(
                      isJson ? Icons.data_object : Icons.picture_as_pdf,
                      color: isJson ? Colors.orange : Colors.red,
                      size: 28,
                    ),
                    title: Text(
                      file['fileName'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    subtitle: Text(
                      "${file['type']} • ${file['sizeFormatted']}\n${file['fullPath']}",
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    isThreeLine: true,
                    trailing: ElevatedButton.icon(
                      onPressed: _isLoading ? null : () => _importFileToDatabase(file['fullPath'], file['fileName']),
                      icon: const Icon(Icons.input, size: 14),
                      label: const Text("Nhập DB", style: TextStyle(fontSize: 11)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1976D2),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // TAB 2: HÓA ĐƠN XUẤT (E:\hoadon)
  Widget _buildHoadonTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Thẻ thông tin thư mục xuất
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.folder_special, color: Color(0xFF1976D2), size: 26),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Thư mục Hóa Đơn Xuất:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(_hoadonDir, style: const TextStyle(fontSize: 12, color: Color(0xFF1976D2), fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(10)),
                      child: Text("${_hoadonFiles.length} file PDF", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0369A1))),
                    ),
                  ],
                ),
                const Divider(height: 14),
                Text(
                  "Mỗi khi bấm Xuất Hóa đơn, hệ thống sẽ kết xuất file PDF chuẩn y tế và lưu thẳng vào $_hoadonDir.",
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Nút xuất hóa đơn ra thư mục cấu hình
          ElevatedButton.icon(
            onPressed: _isLoading ? null : _exportInvoicePdf,
            icon: const Icon(Icons.picture_as_pdf, size: 20),
            label: Text(
              'XUẤT HÓA ĐƠN PDF RA THƯ MỤC $_hoadonDir',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD32F2F),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
          const SizedBox(height: 16),

          // Danh sách các file PDF đã xuất trong thư mục cấu hình
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  "Danh sách hóa đơn PDF trong $_hoadonDir:",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: _scanDirectories,
                tooltip: 'Làm mới',
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (_hoadonFiles.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                "Chưa có tệp PDF nào trong $_hoadonDir.\nBấm nút đỏ 'XUẤT HÓA ĐƠN PDF' ở trên để tạo ngay.",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _hoadonFiles.length,
              itemBuilder: (ctx, idx) {
                final file = _hoadonFiles[idx];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  child: ListTile(
                    leading: const Icon(Icons.picture_as_pdf, color: Colors.red, size: 28),
                    title: Text(
                      file['fileName'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    subtitle: Text(
                      "${file['type']} • ${file['sizeFormatted']}\n${file['fullPath']}",
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    isThreeLine: true,
                    trailing: ElevatedButton(
                      onPressed: () => _viewInvoiceDetail(file),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1976D2),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text("Xem", style: TextStyle(fontSize: 11)),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
