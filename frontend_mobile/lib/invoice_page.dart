import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'invoice.dart';
import 'invoice_repository.dart';
import 'session_helper.dart';
import 'helper.dart';
import 'pagination_bar.dart';
import 'config/api_constants.dart';

class InvoicePage extends StatefulWidget {
  final String title;
  const InvoicePage({super.key, required this.title});

  @override
  State<InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<InvoicePage> {
  List<Invoice> _invoices = [];
  bool _isLoading = false;
  bool _isAdmin = false;
  String _pageTitle = '';
  bool _isInitialized = false;

  final TextEditingController _searchController = TextEditingController();
  String _selectedStatus = 'Tất cả';
  DateTime? _fromDate;
  DateTime? _toDate;

  int _currentPage = 1;
  final int _pageSize = 8;
  int _totalCount = 0;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      _isInitialized = true;
      _checkRoleAndLoad();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _checkRoleAndLoad() async {
    final actualAdmin = await SessionHelper.isAdmin;
    final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final myOrdersOnly = args != null && args['myOrdersOnly'] == true;
    final viewAsAdmin = actualAdmin && !myOrdersOnly;

    if (mounted) {
      setState(() {
        _isAdmin = viewAsAdmin;
        _pageTitle = viewAsAdmin ? 'Quản lý đơn hàng (Admin)' : 'Đơn hàng của tôi';
      });
      _loadInvoices();
    }
  }

  Future<void> _loadInvoices() async {
    setState(() => _isLoading = true);
    final res = await InvoiceRepository.getInvoicesPaged(
      isAdmin: _isAdmin,
      search: _searchController.text.trim(),
      status: _selectedStatus == 'Tất cả' ? null : _selectedStatus,
      fromDate: _fromDate,
      toDate: _toDate,
      pageIndex: _currentPage,
      pageSize: _pageSize,
    );

    if (mounted) {
      setState(() {
        _invoices = res['items'] as List<Invoice>;
        _totalCount = res['totalCount'] as int;
        _isLoading = false;
      });
    }
  }

  void _onSearch() {
    setState(() => _currentPage = 1);
    _loadInvoices();
  }

  void _onResetFilters() {
    _searchController.clear();
    setState(() {
      _selectedStatus = 'Tất cả';
      _fromDate = null;
      _toDate = null;
      _currentPage = 1;
    });
    _loadInvoices();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initialDate = isFrom ? (_fromDate ?? DateTime.now()) : (_toDate ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
        _currentPage = 1;
      });
      _loadInvoices();
    }
  }

  // --- TÍCH HỢP XUẤT HÓA ĐƠN PDF ---
  Future<void> _exportInvoice(int orderId, String orderCode) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.red),
                SizedBox(height: 16),
                Text('Đang xuất Hóa đơn PDF trên máy chủ...', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/AdvancedFeatures/pdf/export-invoice/$orderId'),
      ).timeout(const Duration(seconds: 10));

      if (mounted) Navigator.pop(context); // Đóng loading

      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        final fileName = data['fileName'] ?? 'HoaDon_HealthCare_$orderCode.pdf';
        final driveEFilePath = data['driveEFilePath'] ?? data['exportDirectory'] ?? fileName;

        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 28),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Xuất Hóa Đơn Thành Công', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mã đơn: $orderCode', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 6),
                  Text('Tệp hóa đơn: $fileName', style: const TextStyle(color: Colors.blueGrey, fontSize: 13)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.folder, color: Colors.amber, size: 24),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Đã lưu trực tiếp tại:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              Text(
                                driveEFilePath,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('File PDF đã sẵn sàng trên máy tính để in ấn hoặc gửi khách hàng.', style: TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00796B),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('ĐÓNG'),
                ),
              ],
            ),
          );
        }
      } else {
        if (mounted) {
          showMessage(context, 'Lỗi xuất hóa đơn: mã ${res.statusCode}');
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Đóng loading nếu còn
        showMessage(context, 'Lỗi kết nối khi xuất PDF: $e');
      }
    }
  }

  // --- NÚT NHẬP ĐƠN HÀNG: CHỈ CHỌN TỆP TRỰC TIẾP TỪ THƯ MỤC ĐIỆN THOẠI ---
  Future<void> _pickAndImportFromPhone() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'pdf', 'txt'],
      );

      if (files.isEmpty) return;

      final file = files.first;

      if (!mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Color(0xFF00796B)),
                  SizedBox(height: 14),
                  Text('Đang nạp tệp vào hệ thống & Database...', style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ),
      );

      final req = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConstants.baseUrl}/AdvancedFeatures/pdf/upload-mobile-pdf'),
      );

      final bytes = await file.readAsBytes();
      req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: file.name));

      final streamedRes = await req.send().timeout(const Duration(seconds: 15));
      final res = await http.Response.fromStream(streamedRes);

      if (mounted) Navigator.pop(context); // Đóng loading

      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        final driveEPath = data['driveEPath'] ?? data['localPath'] ?? file.name;

        // Nạp thẳng vào Database SQL Server
        await _executeImportFromPath(driveEPath, file.name);
      } else {
        if (mounted) {
          showMessage(context, 'Lỗi tải tệp: ${res.statusCode}');
        }
      }
    } catch (e) {
      if (mounted) {
        showMessage(context, 'Lỗi chọn tệp: $e');
      }
    }
  }

  // Thực thi nhập tệp vào Database SQL Server
  Future<void> _executeImportFromPath(String filePath, String fileName) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF00796B)),
                SizedBox(height: 14),
                Text('Đang nạp đơn hàng vào Database SQL Server...', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/AdvancedFeatures/pdf/import-from-drive-e?filePath=${Uri.encodeComponent(filePath)}',
      );
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'filePath': filePath, 'fileName': fileName}),
      ).timeout(const Duration(seconds: 10));

      if (mounted) Navigator.pop(context); // Đóng loading

      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 28),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Nhập Đơn Hàng Thành Công!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tệp nhập: $fileName', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Mã đơn tạo: ${data['orderCode']}', style: const TextStyle(color: Color(0xFF00796B), fontWeight: FontWeight.bold)),
                  Text('Khách hàng: ${data['receiverName']}'),
                  Text('Tổng tiền: ${data['totalAmountFormatted']}'),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Text(
                      '✓ Dữ liệu đã lưu trực tiếp vào Database SQL Server & ${data['sourceDirectory'] ?? 'thư mục nhập máy chủ'}!',
                      style: const TextStyle(fontSize: 12, color: Colors.green),
                    ),
                  ),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _loadInvoices(); // Làm mới danh sách đơn hàng
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00796B),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('XEM DANH SÁCH ĐƠN HÀNG'),
                ),
              ],
            ),
          );
        }
      } else {
        if (mounted) {
          showMessage(context, 'Lỗi nạp tệp: ${res.statusCode}');
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        showMessage(context, 'Lỗi kết nối khi nạp tệp: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00796B);
    final totalPages = (_totalCount / _pageSize).ceil();

    return Scaffold(
      appBar: AppBar(
        title: Text(_pageTitle.isNotEmpty ? _pageTitle : widget.title),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới',
            onPressed: _loadInvoices,
          ),
        ],
      ),
      body: Column(
        children: [
          // Nút Nhập đơn hàng cho Admin
          if (_isAdmin)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _pickAndImportFromPhone,
                  icon: const Icon(Icons.file_upload_outlined, size: 20),
                  label: const Text(
                    'Nhập đơn hàng',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 1,
                  ),
                ),
              ),
            ),
          // Filter & Search Header
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.grey.shade100,
            child: Column(
              children: [
                // Search Box & Status Dropdown
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: _isAdmin ? 'Tìm mã đơn, tên, SĐT...' : 'Tìm mã đơn, sản phẩm...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        onSubmitted: (_) => _onSearch(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _onSearch,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      child: const Text('Tìm'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Status Filter & Date Filters
                Row(
                  children: [
                    // Status Dropdown
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedStatus,
                          isDense: true,
                          style: const TextStyle(fontSize: 13, color: Colors.black87),
                          items: ['Tất cả', 'Pending', 'Shipping', 'Completed', 'Cancelled']
                              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedStatus = val;
                                _currentPage = 1;
                              });
                              _loadInvoices();
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Date Filters (Admin or Member)
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                backgroundColor: Colors.white,
                              ),
                              onPressed: () => _pickDate(isFrom: true),
                              child: Text(
                                _fromDate == null ? 'Từ ngày' : dateFormat.format(_fromDate!),
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                backgroundColor: Colors.white,
                              ),
                              onPressed: () => _pickDate(isFrom: false),
                              child: Text(
                                _toDate == null ? 'Đến ngày' : dateFormat.format(_toDate!),
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_searchController.text.isNotEmpty ||
                        _selectedStatus != 'Tất cả' ||
                        _fromDate != null ||
                        _toDate != null)
                      IconButton(
                        icon: const Icon(Icons.clear, color: Colors.red, size: 20),
                        tooltip: 'Xóa bộ lọc',
                        onPressed: _onResetFilters,
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Invoices List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _invoices.isEmpty
                    ? const Center(child: Text('Không tìm thấy đơn hàng nào.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _invoices.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final item = _invoices[idx];
                          return Card(
                            elevation: 1.5,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(item.orderCode,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                      Chip(
                                        label: Text(
                                          item.orderStatus,
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                        backgroundColor: _getStatusColor(item.orderStatus),
                                        padding: EdgeInsets.zero,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text('Người nhận: ${item.receiverName} (${item.receiverPhone})'),
                                  Text('Địa chỉ: ${item.shippingAddress}',
                                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                  Text('Ngày đặt: ${dateTimeFormat.format(item.orderDate)}',
                                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                  const Divider(),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        currencyFormat.format(item.totalAmount),
                                        style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 15),
                                      ),
                                      Wrap(
                                        spacing: 6,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          if (_isAdmin)
                                            IconButton(
                                              icon: const Icon(Icons.edit, size: 20, color: Colors.blue),
                                              tooltip: 'Cập nhật trạng thái đơn hàng',
                                              onPressed: () => _onUpdateStatus(item),
                                            ),
                                          ElevatedButton.icon(
                                            onPressed: () => _onDetails(item.id),
                                            icon: const Icon(Icons.visibility, size: 14),
                                            label: const Text('Chi tiết'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: primaryColor,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            ),
                                          ),
                                          // Nút Xuất Hóa Đơn PDF (E:\hoadon)
                                          ElevatedButton.icon(
                                            onPressed: () => _exportInvoice(item.id, item.orderCode),
                                            icon: const Icon(Icons.picture_as_pdf, size: 14),
                                            label: Text(
                                              _isAdmin ? 'Xuất PDF' : 'Xuất Hóa đơn',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.red.shade700,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),

          // Pagination Bar
          if (totalPages > 1)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4),
              color: Colors.white,
              child: PaginationBar(
                currentPage: _currentPage,
                totalPages: totalPages,
                onPageChanged: (page) {
                  setState(() => _currentPage = page);
                  _loadInvoices();
                },
              ),
            ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'shipping':
        return Colors.blue;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return const Color(0xFF00796B);
    }
  }

  void _onDetails(int id) async {
    await Navigator.pushNamed(context, '/invoiceDetails', arguments: id);
  }

  void _onUpdateStatus(Invoice item) async {
    String currentStatus = item.orderStatus;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Đổi trạng thái: ${item.orderCode}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: ['Pending', 'Shipping', 'Completed', 'Cancelled'].map((s) {
              return RadioListTile<String>(
                title: Text(s),
                value: s,
                groupValue: currentStatus,
                onChanged: (val) => setDialogState(() => currentStatus = val!),
              );
            }).toList(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('LƯU')),
          ],
        ),
      ),
    );

    if (ok == true) {
      final success = await InvoiceRepository.updateStatus(item.id, currentStatus);
      if (success && mounted) {
        showMessage(context, 'Cập nhật trạng thái thành công!');
        _loadInvoices();
      }
    }
  }
}
