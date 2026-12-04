import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'cart.dart';
import 'cart_repository.dart';
import 'invoice_repository.dart';
import 'session_helper.dart';
import 'helper.dart';

class CartPage extends StatefulWidget {
  final String title;
  const CartPage({super.key, required this.title});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  List<CartItem> _carts = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCart();
  }

  Future<void> _loadCart() async {
    setState(() => _isLoading = true);
    final data = await CartRepository.getCart();
    if (mounted) {
      setState(() {
        _carts = data;
        _isLoading = false;
      });
    }
  }

  double get _totalAmount => _carts.fold(0.0, (sum, item) => sum + item.totalPrice);

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00796B);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _carts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shopping_cart_outlined, size: 70, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text('Giỏ hàng của bạn đang trống', style: TextStyle(fontSize: 16)),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _carts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final item = _carts[idx];
                          return Card(
                            elevation: 1,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            child: Padding(
                              padding: const EdgeInsets.all(10.0),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      width: 60,
                                      height: 60,
                                      child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                                          ? CachedNetworkImage(imageUrl: item.imageUrl!, fit: BoxFit.cover)
                                          : const Icon(Icons.medical_services_outlined),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        const SizedBox(height: 4),
                                        Text(currencyFormat.format(item.price), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ),
                                  // Stepper
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove, size: 18),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () async {
                                          if (item.quantity > 1) {
                                            await CartRepository.updateQuantity(item.productId, item.quantity - 1);
                                            _loadCart();
                                          } else {
                                            await CartRepository.removeFromCart(item.productId);
                                            _loadCart();
                                          }
                                        },
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                        child: Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add, size: 18),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () async {
                                          await CartRepository.updateQuantity(item.productId, item.quantity + 1);
                                          _loadCart();
                                        },
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                        onPressed: () async {
                                          await CartRepository.removeFromCart(item.productId);
                                          _loadCart();
                                        },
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

                    // Total & Checkout
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6, offset: const Offset(0, -3)),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Tổng tiền:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              Text(currencyFormat.format(_totalAmount), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton.icon(
                              onPressed: _onCheckout,
                              label: const Text('TIẾN HÀNH THANH TOÁN', style: TextStyle(fontWeight: FontWeight.bold)),
                              icon: const Icon(Icons.shopping_cart_checkout),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  void _onCheckout() async {
    var isLoggedIn = await SessionHelper.isLoggedIn;
    if (!isLoggedIn) {
      if (!mounted) return;
      showMessage(context, 'Vui lòng đăng nhập tài khoản trước khi đặt hàng!', isError: true);
      final loginResult = await Navigator.pushNamed(context, '/login');
      if (!mounted) return;
      isLoggedIn = await SessionHelper.isLoggedIn;
      if (loginResult != true || !isLoggedIn) return;
      await _loadCart();
      if (!mounted || _carts.isEmpty) return;
    }

    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final addressController = TextEditingController();
    String paymentMethod = 'COD';

    final name = await SessionHelper.fullName;
    final phone = await SessionHelper.phone;
    final address = await SessionHelper.address;

    if (name != null && name.isNotEmpty) nameController.text = name;
    if (phone != null && phone.isNotEmpty) phoneController.text = phone;
    if (address != null && address.isNotEmpty) addressController.text = address;

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Thông tin giao hàng & Thanh toán'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.teal.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_user, size: 20, color: Colors.teal),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tài khoản: ${(name != null && name.isNotEmpty) ? name : 'Thành viên'}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.teal),
                        ),
                      ),
                    ],
                  ),
                ),
                TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Họ tên người nhận *')),
                const SizedBox(height: 8),
                TextField(controller: phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Số điện thoại *')),
                const SizedBox(height: 8),
                TextField(controller: addressController, decoration: const InputDecoration(labelText: 'Địa chỉ nhận hàng *')),
                const SizedBox(height: 12),
                const Align(alignment: Alignment.centerLeft, child: Text('Phương thức thanh toán:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                RadioListTile<String>(
                  title: const Text('Thanh toán khi nhận hàng (COD)'),
                  value: 'COD',
                  groupValue: paymentMethod,
                  onChanged: (val) => setDialogState(() => paymentMethod = val!),
                ),
                RadioListTile<String>(
                  title: const Text('Chuyển khoản VietQR'),
                  value: 'VietQR',
                  groupValue: paymentMethod,
                  onChanged: (val) => setDialogState(() => paymentMethod = val!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty || phoneController.text.trim().isEmpty || addressController.text.trim().isEmpty) {
                  showMessage(ctx, 'Vui lòng điền đầy đủ thông tin!', isError: true);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('XÁC NHẬN ĐẶT HÀNG'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final items = _carts.map((c) => {'productId': c.productId, 'quantity': c.quantity}).toList();
      final result = await InvoiceRepository.createInvoice(
        receiverName: nameController.text.trim(),
        receiverPhone: phoneController.text.trim(),
        shippingAddress: addressController.text.trim(),
        paymentMethod: paymentMethod,
        items: items,
      );

      if (result.success && result.invoice != null) {
        final invoice = result.invoice!;
        await CartRepository.clearCart();
        if (!mounted) return;

        if (paymentMethod == 'VietQR') {
          final qrData = await InvoiceRepository.getVietQr(invoice.id);
          final qrUrl = qrData?['qrImageUrl'] ?? qrData?['qrDataUrl'];
          if (mounted && qrData != null && qrUrl != null) {
            await showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Mã thanh toán VietQR'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.network(qrUrl, height: 200),
                    const SizedBox(height: 8),
                    Text('Đơn hàng: ${invoice.orderCode}'),
                    Text('Số tiền: ${currencyFormat.format(invoice.totalAmount)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                  ],
                ),
                actions: [
                  ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('ĐÃ CHUYỂN KHOẢN')),
                ],
              ),
            );
          }
        }

        if (mounted) {
          showMessage(context, 'Đặt hàng thành công! Mã đơn: ${invoice.orderCode}');
          Navigator.pop(context);
        }
      } else {
        if (mounted) showMessage(context, result.message, isError: true);
      }
    }
  }
}
