import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'product.dart';
import 'product_repository.dart';
import 'cart_repository.dart';
import 'helper.dart';

class DetailsPage extends StatefulWidget {
  final String title;
  const DetailsPage({super.key, required this.title});

  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  int? _id;
  Product? _product;
  List<Product> _related = [];
  bool _isLoading = false;
  int _quantity = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_id == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is int) {
        _id = args;
        _loadData();
      }
    }
  }

  Future<void> _loadData() async {
    if (_id == null) return;
    setState(() => _isLoading = true);
    final prod = await ProductRepository.getProductById(_id!);
    final related = await ProductRepository.getRelatedProducts(_id!);
    if (mounted) {
      setState(() {
        _product = prod;
        _related = related;
        _isLoading = false;
      });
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
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _product == null
              ? const Center(child: Text('Không tìm thấy thông tin sản phẩm.'))
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Image
                      Container(
                        height: 250,
                        color: Colors.white,
                        child: _product!.imageUrl != null && _product!.imageUrl!.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: _product!.imageUrl!,
                                fit: BoxFit.contain,
                                errorWidget: (_, __, ___) => const Icon(Icons.medical_services_outlined, size: 80, color: primaryColor),
                              )
                            : const Icon(Icons.medical_services_outlined, size: 80, color: primaryColor),
                      ),
                      const SizedBox(height: 12),

                      // Details
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _product!.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              currencyFormat.format(_product!.price),
                              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 12),

                            // Table of Specs
                            Table(
                              border: TableBorder.all(color: Colors.grey.shade300),
                              children: [
                                TableRow(children: [
                                  const Padding(padding: EdgeInsets.all(8), child: Text('Danh mục', style: TextStyle(fontWeight: FontWeight.bold))),
                                  Padding(padding: const EdgeInsets.all(8), child: Text(_product!.categoryName ?? 'Y tế')),
                                ]),
                                TableRow(children: [
                                  const Padding(padding: EdgeInsets.all(8), child: Text('Nhà sản xuất', style: TextStyle(fontWeight: FontWeight.bold))),
                                  Padding(padding: const EdgeInsets.all(8), child: Text(_product!.manufacturer ?? 'Chính hãng')),
                                ]),
                                TableRow(children: [
                                  const Padding(padding: EdgeInsets.all(8), child: Text('Đơn vị tính', style: TextStyle(fontWeight: FontWeight.bold))),
                                  Padding(padding: const EdgeInsets.all(8), child: Text(_product!.unit ?? 'Hộp')),
                                ]),
                                TableRow(children: [
                                  const Padding(padding: EdgeInsets.all(8), child: Text('Tồn kho', style: TextStyle(fontWeight: FontWeight.bold))),
                                  Padding(padding: const EdgeInsets.all(8), child: Text('${_product!.stockQuantity}')),
                                ]),
                              ],
                            ),
                            const SizedBox(height: 14),

                            const Text('Mô tả sản phẩm:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 6),
                            Text(
                              _product!.description != null && _product!.description!.isNotEmpty
                                  ? _product!.description!
                                  : 'Sản phẩm y tế chính hãng, đạt tiêu chuẩn chất lượng cao.',
                              style: TextStyle(color: Colors.grey.shade800, height: 1.4),
                            ),
                            const SizedBox(height: 20),

                            // Quantity Selector
                            Row(
                              children: [
                                const Text('Số lượng:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                const SizedBox(width: 12),
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () {
                                    if (_quantity > 1) setState(() => _quantity--);
                                  },
                                ),
                                Text('$_quantity', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () {
                                    setState(() => _quantity++);
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Add to cart button
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: ElevatedButton.icon(
                                onPressed: _onAddToCart,
                                icon: const Icon(Icons.add_shopping_cart),
                                label: const Text('THÊM VÀO GIỎ HÀNG', style: TextStyle(fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Related Products
                            if (_related.isNotEmpty) ...[
                              const Text('Sản phẩm liên quan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 160,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _related.length,
                                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                                  itemBuilder: (context, idx) {
                                    final r = _related[idx];
                                    return InkWell(
                                      onTap: () {
                                        setState(() {
                                          _id = r.id;
                                          _loadData();
                                        });
                                      },
                                      child: Container(
                                        width: 120,
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          border: Border.all(color: Colors.grey.shade300),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: r.imageUrl != null
                                                  ? CachedNetworkImage(imageUrl: r.imageUrl!, fit: BoxFit.cover, width: double.infinity)
                                                  : const Icon(Icons.medical_services_outlined),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                            Text(currencyFormat.format(r.price), style: const TextStyle(fontSize: 11, color: Colors.red)),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 30),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  void _onAddToCart() async {
    if (_product == null) return;
    await CartRepository.addToCart(_product!.id, _product!.name, _product!.price, _product!.imageUrl, _quantity);
    if (mounted) {
      showMessage(context, 'Đã thêm $_quantity "${_product!.name}" vào giỏ hàng!');
    }
  }
}
