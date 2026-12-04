import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'invoice.dart';
import 'invoice_repository.dart';
import 'helper.dart';
import 'config/api_constants.dart';

class InvoiceDetailsPage extends StatefulWidget {
  final String title;
  const InvoiceDetailsPage({super.key, required this.title});

  @override
  State<InvoiceDetailsPage> createState() => _InvoiceDetailsPageState();
}

class _InvoiceDetailsPageState extends State<InvoiceDetailsPage> {
  int? _id;
  Invoice? _invoice;
  bool _isLoading = false;
  bool _isExporting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is int) {
        _id = args;
        _loadInvoice();
      }
    }
  }

  Future<void> _loadInvoice() async {
    if (_id == null) return;
    setState(() => _isLoading = true);
    final data = await InvoiceRepository.getInvoiceById(_id!);
    if (mounted) {
      setState(() {
        _invoice = data;
        _isLoading = false;
      });
    }
  }

  Future<void> _exportInvoice() async {
    if (_invoice == null) return;
    setState(() => _isExporting = true);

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
                CircularProgressIndicator(color: Colors.red),
                SizedBox(height: 14),
                Text('Đang xuất Hóa đơn PDF trên máy chủ...', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/AdvancedFeatures/pdf/export-invoice/${_invoice!.id}'),
      ).timeout(const Duration(seconds: 10));

      if (mounted) Navigator.pop(context); // Đóng loading

      if (res.statusCode == 200) {
        final data = json.decode(utf8.decode(res.bodyBytes));
        final fileName = data['fileName'] ?? 'HoaDon_HealthCare_${_invoice!.orderCode}.pdf';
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
                  Text('Mã đơn: ${_invoice!.orderCode}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
                  const Text('File PDF đã sẵn sàng trên máy tính để in ấn hoặc bảo hành.', style: TextStyle(fontSize: 12, color: Colors.black87)),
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
        Navigator.pop(context);
        showMessage(context, 'Lỗi kết nối khi xuất PDF: $e');
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00796B);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (_invoice != null)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              tooltip: 'Xuất hóa đơn PDF',
              onPressed: _isExporting ? null : _exportInvoice,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _invoice == null
              ? const Center(child: Text('Không tìm thấy thông tin đơn hàng.'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header card
                      Card(
                        elevation: 1.5,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Mã đơn hàng: ${_invoice!.orderCode}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 4),
                              Text('Trạng thái: ${_invoice!.orderStatus}', style: const TextStyle(fontWeight: FontWeight.bold, color: primaryColor)),
                              Text('Thanh toán: ${_invoice!.paymentMethod} (${_invoice!.paymentStatus})'),
                              const Divider(),
                              Text('Người nhận: ${_invoice!.receiverName}'),
                              Text('Số điện thoại: ${_invoice!.receiverPhone}'),
                              Text('Địa chỉ giao hàng: ${_invoice!.shippingAddress}'),
                              Text('Thời gian đặt: ${dateTimeFormat.format(_invoice!.orderDate)}'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      const Text('Danh sách sản phẩm', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 8),

                      // Items list
                      ..._invoice!.items.map((item) {
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: SizedBox(
                                    width: 50,
                                    height: 50,
                                    child: item.productImageUrl != null && item.productImageUrl!.isNotEmpty
                                        ? CachedNetworkImage(imageUrl: item.productImageUrl!, fit: BoxFit.cover)
                                        : const Icon(Icons.medical_services_outlined),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      Text('${currencyFormat.format(item.unitPrice)} x ${item.quantity}'),
                                    ],
                                  ),
                                ),
                                Text(
                                  currencyFormat.format(item.totalPrice),
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 14),

                      // Total
                      Card(
                        color: Colors.grey.shade50,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Tổng thanh toán:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              Text(currencyFormat.format(_invoice!.totalAmount), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // NÚT XUẤT HÓA ĐƠN PDF
                      ElevatedButton.icon(
                        onPressed: _isExporting ? null : _exportInvoice,
                        icon: const Icon(Icons.picture_as_pdf, color: Colors.white),
                        label: Text(
                          _isExporting ? 'Đang xuất hóa đơn...' : 'XUẤT HÓA ĐƠN PDF',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          elevation: 2,
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
