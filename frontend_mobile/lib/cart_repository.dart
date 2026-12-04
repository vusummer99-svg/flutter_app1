import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'config/api_constants.dart';
import 'cart.dart';
import 'db_helper.dart';
import 'session_helper.dart';

class CartRepository {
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

  static Future<void> syncLocalCartToServer() async {
    final isAuth = await SessionHelper.isLoggedIn;
    if (!isAuth) return;

    final localItems = await DbHelper.instance.getTempCartItems();
    if (localItems.isEmpty) return;

    var allSynced = true;
    final headers = await _getHeaders();
    final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.cart}');
    for (final item in localItems) {
      try {
        final res = await http.post(
          url,
          headers: headers,
          body: jsonEncode({'productId': item.productId, 'quantity': item.quantity}),
        );
        if (res.statusCode != 200) {
          allSynced = false;
        }
      } catch (e) {
        allSynced = false;
        debugPrint('Lỗi đồng bộ giỏ hàng SQLite -> Server: $e');
      }
    }

    if (allSynced) {
      await DbHelper.instance.clearTempCart();
    }
  }

  static Future<void> clearLocalTempCart() async {
    await DbHelper.instance.clearTempCart();
  }

  static Future<List<CartItem>> getCart() async {
    final isAuth = await SessionHelper.isLoggedIn;
    if (isAuth) {
      try {
        final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.cart}');
        final res = await http.get(url, headers: await _getHeaders());
        if (res.statusCode == 200) {
          final json = jsonDecode(utf8.decode(res.bodyBytes));
          return (json['items'] as List<dynamic>?)
                  ?.map((e) => CartItem.fromJson(e))
                  .toList() ??
              [];
        }
      } catch (e) {
        debugPrint('Lỗi đọc giỏ hàng server: $e');
      }
    }
    return await DbHelper.instance.getTempCartItems();
  }

  static Future<void> addToCart(int productId, String name, double price, String? imageUrl, int quantity) async {
    final isAuth = await SessionHelper.isLoggedIn;
    if (isAuth) {
      try {
        final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.cart}');
        final res = await http.post(
          url,
          headers: await _getHeaders(),
          body: jsonEncode({'productId': productId, 'quantity': quantity}),
        );
        debugPrint('Server Cart Status: ${res.statusCode}');
        if (res.statusCode == 200) return;
      } catch (e) {
        debugPrint('Lỗi đồng bộ giỏ hàng server: $e');
      }
    }

    try {
      await DbHelper.instance.addToTempCart(productId, name, price, imageUrl, quantity);
    } catch (e) {
      debugPrint('Lỗi lưu giỏ hàng SQLite: $e');
    }
  }

  static Future<void> updateQuantity(int productId, int quantity) async {
    final isAuth = await SessionHelper.isLoggedIn;
    if (isAuth) {
      try {
        final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.cart}/$productId');
        final res = await http.put(
          url,
          headers: await _getHeaders(),
          body: jsonEncode({'quantity': quantity}),
        );
        if (res.statusCode == 200) return;
      } catch (e) {
        debugPrint('Lỗi cập nhật giỏ hàng server: $e');
      }
    }

    try {
      await DbHelper.instance.updateTempCartQuantity(productId, quantity);
    } catch (e) {
      debugPrint('Lỗi cập nhật giỏ hàng SQLite: $e');
    }
  }

  static Future<void> removeFromCart(int productId) async {
    final isAuth = await SessionHelper.isLoggedIn;
    if (isAuth) {
      try {
        final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.cart}/$productId');
        final res = await http.delete(url, headers: await _getHeaders());
        if (res.statusCode == 200) return;
      } catch (e) {
        debugPrint('Lỗi xóa giỏ hàng server: $e');
      }
    }

    try {
      await DbHelper.instance.removeTempCartItem(productId);
    } catch (e) {
      debugPrint('Lỗi xóa giỏ hàng SQLite: $e');
    }
  }

  static Future<void> clearCart() async {
    try {
      await DbHelper.instance.clearTempCart();
    } catch (e) {
      debugPrint('Lỗi dọn giỏ hàng SQLite: $e');
    }

    final isAuth = await SessionHelper.isLoggedIn;
    if (isAuth) {
      try {
        final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.cart}');
        await http.delete(url, headers: await _getHeaders());
      } catch (e) {
        debugPrint('Lỗi dọn giỏ hàng server: $e');
      }
    }
  }
}
