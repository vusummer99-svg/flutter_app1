import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'config/api_constants.dart';
import 'product.dart';
import 'session_helper.dart';

class PagedProductResult {
  final List<Product> items;
  final int pageIndex;
  final int pageSize;
  final int totalCount;
  final int totalPages;

  PagedProductResult({
    required this.items,
    required this.pageIndex,
    required this.pageSize,
    required this.totalCount,
    required this.totalPages,
  });
}

class ProductRepository {
  static String formatPriceValue(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();
  }

  static double? parsePriceInput(String raw) {
    var text = raw.trim().replaceAll(' ', '');
    if (text.isEmpty) return null;
    if (RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(text)) {
      text = text.replaceAll('.', '').replaceAll(',', '');
    } else if (text.contains(',') && !text.contains('.')) {
      text = text.replaceAll(',', '.');
    }
    return double.tryParse(text);
  }

  static Future<Map<String, String>> _getHeaders({bool isMultipart = false}) async {
    final token = await SessionHelper.token;
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (!isMultipart) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future<PagedProductResult> getProducts({
    int? categoryId,
    String? search,
    String? sortBy,
    int pageIndex = 1,
    int pageSize = 8,
  }) async {
    var query = 'pageIndex=$pageIndex&pageSize=$pageSize';
    if (categoryId != null) query += '&categoryId=$categoryId';
    if (search != null && search.isNotEmpty) query += '&search=${Uri.encodeComponent(search)}';
    if (sortBy != null && sortBy.isNotEmpty) query += '&sortBy=$sortBy';

    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.products}?$query');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        final items = (json['items'] as List<dynamic>).map((e) => Product.fromJson(e)).toList();
        return PagedProductResult(
          items: items,
          pageIndex: json['pageIndex'] ?? pageIndex,
          pageSize: json['pageSize'] ?? pageSize,
          totalCount: json['totalCount'] ?? items.length,
          totalPages: json['totalPages'] ?? 1,
        );
      }
    } catch (_) {}
    return PagedProductResult(items: [], pageIndex: 1, pageSize: pageSize, totalCount: 0, totalPages: 1);
  }

  static Future<List<Product>> getLatestProducts({int page = 1, int pageSize = 6}) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.latestProducts}?pageIndex=$page&pageSize=$pageSize');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        final items = (json['items'] as List<dynamic>).map((e) => Product.fromJson(e)).toList();
        return items;
      }
    } catch (_) {}
    return [];
  }

  static Future<Product?> getProductById(int id) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.products}/$id');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        return Product.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
      }
    } catch (_) {}
    return null;
  }

  static Future<List<Product>> getRelatedProducts(int id) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.products}/$id/related');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        final items = (json['items'] as List<dynamic>).map((e) => Product.fromJson(e)).toList();
        return items;
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> addProduct({
    required String name,
    required int categoryId,
    required double price,
    required double originalPrice,
    required int stockQuantity,
    String? unit,
    String? manufacturer,
    String? description,
    File? imageFile,
  }) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.products}');
      final req = http.MultipartRequest('POST', url);
      req.headers.addAll(await _getHeaders(isMultipart: true));
      req.fields['name'] = name;
      req.fields['categoryId'] = categoryId.toString();
      req.fields['price'] = formatPriceValue(price);
      req.fields['originalPrice'] = formatPriceValue(originalPrice);
      req.fields['stockQuantity'] = stockQuantity.toString();
      req.fields['unit'] = unit ?? 'Hộp';
      if (manufacturer != null) req.fields['manufacturer'] = manufacturer;
      if (description != null) req.fields['description'] = description;
      req.fields['isActive'] = 'true';
      if (imageFile != null && await imageFile.exists()) {
        req.files.add(await http.MultipartFile.fromPath('imageFile', imageFile.path));
      }
      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return {'success': res.statusCode == 200 || res.statusCode == 201, 'message': data['message'] ?? 'Thêm sản phẩm thành công!'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  static Future<Map<String, dynamic>> updateProduct({
    required int id,
    required String name,
    required int categoryId,
    required double price,
    required double originalPrice,
    required int stockQuantity,
    String? unit,
    String? manufacturer,
    String? description,
    File? imageFile,
  }) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.products}/$id');
      final req = http.MultipartRequest('PUT', url);
      req.headers.addAll(await _getHeaders(isMultipart: true));
      req.fields['name'] = name;
      req.fields['categoryId'] = categoryId.toString();
      req.fields['price'] = formatPriceValue(price);
      req.fields['originalPrice'] = formatPriceValue(originalPrice);
      req.fields['stockQuantity'] = stockQuantity.toString();
      req.fields['unit'] = unit ?? 'Hộp';
      if (manufacturer != null) req.fields['manufacturer'] = manufacturer;
      if (description != null) req.fields['description'] = description;
      req.fields['isActive'] = 'true';
      if (imageFile != null && await imageFile.exists()) {
        req.files.add(await http.MultipartFile.fromPath('imageFile', imageFile.path));
      }
      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return {'success': res.statusCode == 200, 'message': data['message'] ?? 'Cập nhật sản phẩm thành công!'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  static Future<Map<String, dynamic>> deleteProduct(int id) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.products}/$id');
      final res = await http.delete(url, headers: await _getHeaders());
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return {
        'success': res.statusCode == 200,
        'message': data['message'] ?? (res.statusCode == 200 ? 'Đã xóa sản phẩm' : 'Không thể xóa sản phẩm'),
      };
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }
}
