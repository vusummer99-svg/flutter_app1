import 'dart:convert';
import 'package:http/http.dart' as http;
import 'config/api_constants.dart';
import 'invoice.dart';
import 'session_helper.dart';

class CreateInvoiceResult {
  final bool success;
  final String message;
  final Invoice? invoice;

  CreateInvoiceResult({
    required this.success,
    required this.message,
    this.invoice,
  });
}

class InvoiceRepository {
  static Future<Map<String, String>> _getHeaders() async {
    final token = await SessionHelper.token;
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future<CreateInvoiceResult> createInvoice({
    required String receiverName,
    required String receiverPhone,
    required String shippingAddress,
    String? orderNote,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.orders}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          'receiverName': receiverName,
          'receiverPhone': receiverPhone,
          'shippingAddress': shippingAddress,
          'orderNote': orderNote,
          'paymentMethod': paymentMethod,
          'items': items,
        }),
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final invoice = Invoice.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
        return CreateInvoiceResult(
          success: true,
          message: 'Đặt hàng thành công!',
          invoice: invoice,
        );
      } else {
        try {
          final data = jsonDecode(utf8.decode(res.bodyBytes));
          final msg = data['message'] ?? 'Đặt hàng thất bại (mã ${res.statusCode}).';
          return CreateInvoiceResult(success: false, message: msg);
        } catch (_) {
          return CreateInvoiceResult(success: false, message: 'Đặt hàng thất bại (mã ${res.statusCode}).');
        }
      }
    } catch (e) {
      return CreateInvoiceResult(success: false, message: 'Lỗi kết nối máy chủ: $e');
    }
  }

  static Future<Map<String, dynamic>> getInvoicesPaged({
    required bool isAdmin,
    String? search,
    String? status,
    DateTime? fromDate,
    DateTime? toDate,
    int pageIndex = 1,
    int pageSize = 10,
  }) async {
    try {
      var query = 'pageIndex=$pageIndex&pageSize=$pageSize';
      if (search != null && search.isNotEmpty) query += '&search=${Uri.encodeComponent(search)}';
      if (status != null && status.isNotEmpty && status != 'Tất cả') query += '&status=$status';
      if (isAdmin) {
        if (fromDate != null) query += '&fromDate=${fromDate.toIso8601String()}';
        if (toDate != null) query += '&toDate=${toDate.toIso8601String()}';
      }

      final endpoint = isAdmin ? ApiConstants.adminOrders : ApiConstants.myOrders;
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint?$query');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        final items = (json['items'] as List<dynamic>).map((e) => Invoice.fromJson(e)).toList();
        final totalCount = json['totalCount'] as int? ?? items.length;
        return {'items': items, 'totalCount': totalCount};
      }
    } catch (_) {}
    return {'items': <Invoice>[], 'totalCount': 0};
  }

  static Future<List<Invoice>> getMyInvoices({String? search, String? status}) async {
    final res = await getInvoicesPaged(isAdmin: false, search: search, status: status, pageSize: 50);
    return res['items'] as List<Invoice>;
  }

  static Future<List<Invoice>> getAdminInvoices({
    String? search,
    String? status,
    DateTime? fromDate,
    DateTime? toDate,
    int pageIndex = 1,
    int pageSize = 10,
  }) async {
    final res = await getInvoicesPaged(
      isAdmin: true,
      search: search,
      status: status,
      fromDate: fromDate,
      toDate: toDate,
      pageIndex: pageIndex,
      pageSize: pageSize,
    );
    return res['items'] as List<Invoice>;
  }

  static Future<Invoice?> getInvoiceById(int id) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.orders}/$id');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        return Invoice.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> updateStatus(int id, String status, {String? paymentStatus}) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.adminOrders}/$id/status');
      final res = await http.put(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          'orderStatus': status,
          'paymentStatus': ?paymentStatus,
        }),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getVietQr(int id) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}/payments/vietqr/$id');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        return jsonDecode(utf8.decode(res.bodyBytes));
      }
    } catch (_) {}
    return null;
  }
}
