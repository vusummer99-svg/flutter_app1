import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:healthcare_app/cart_page.dart';
import 'package:healthcare_app/db_helper.dart';
import 'package:healthcare_app/main.dart';
import 'package:healthcare_app/product_repository.dart';

void main() {
  testWidgets('HealthCareApp smoke test', (WidgetTester tester) async {
    expect(const MainApp(), isNotNull);
  });

  test('ProductRepository formats and parses exact VND prices', () {
    expect(ProductRepository.parsePriceInput('12000'), 12000.0);
    expect(ProductRepository.parsePriceInput('12.000'), 12000.0);
    expect(ProductRepository.parsePriceInput('12,000'), 12000.0);
    expect(ProductRepository.formatPriceValue(12000.0), '12000');
    expect(ProductRepository.formatPriceValue(12000.5), '12000.5');
    expect(ProductRepository.formatPriceValue(null), '');
  });

  testWidgets('Guest checkout redirects to /login when not logged in', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await DbHelper.instance.clearTempCart();
    await DbHelper.instance.addToTempCart(99, 'Viên nang test', 12000, null, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: const CartPage(title: 'Giỏ hàng'),
        routes: {
          '/login': (_) => const Scaffold(body: Text('LOGIN_SCREEN_MARKER')),
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('TIẾN HÀNH THANH TOÁN'));
    await tester.pumpAndSettle();

    expect(find.text('LOGIN_SCREEN_MARKER'), findsOneWidget);
    expect(find.text('Thông tin giao hàng & Thanh toán'), findsNothing);

    await DbHelper.instance.clearTempCart();
  });
}
