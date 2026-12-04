import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'category.dart';
import 'category_repository.dart';
import 'product.dart';
import 'product_repository.dart';
import 'helper.dart';
import 'pagination_bar.dart';

class ProductManagePage extends StatefulWidget {
  final String title;
  const ProductManagePage({super.key, required this.title});

  @override
  State<ProductManagePage> createState() => _ProductManagePageState();
}

class _ProductManagePageState extends State<ProductManagePage> {
  List<Product> _products = [];
  List<Category> _categories = [];
  int? _selectedCategory;
  bool _isLoading = false;
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final cats = await CategoryRepository.getCategories();
    if (mounted) setState(() => _categories = cats);
  }

  Future<void> _loadProducts({int page = 1}) async {
    setState(() => _isLoading = true);
    final res = await ProductRepository.getProducts(
      categoryId: _selectedCategory,
      search: _searchController.text.trim(),
      pageIndex: page,
      pageSize: 10,
    );
    if (mounted) {
      setState(() {
        _products = res.items;
        _currentPage = res.pageIndex;
        _totalPages = res.totalPages;
        _totalCount = res.totalCount;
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
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Thêm sản phẩm',
            onPressed: () => _showAddEditDialog(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter & Search bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Tìm theo tên sản phẩm...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _loadProducts(page: 1);
                        },
                      ),
                    ),
                    onSubmitted: (_) => _loadProducts(page: 1),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<int?>(
                  value: _selectedCategory,
                  hint: const Text('Tất cả danh mục', style: TextStyle(fontSize: 12)),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Tất cả')),
                    ..._categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedCategory = val);
                    _loadProducts(page: 1);
                  },
                ),
              ],
            ),
          ),

          // Total & page
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Tổng: $_totalCount sản phẩm', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                if (_totalPages > 1)
                  Text('Trang $_currentPage/$_totalPages', style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          ),

          // Product list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _products.isEmpty
                    ? const Center(child: Text('Không tìm thấy sản phẩm nào.'))
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _products.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final item = _products[idx];
                          return Card(
                            elevation: 1,
                            child: ListTile(
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                                      ? CachedNetworkImage(imageUrl: item.imageUrl!, fit: BoxFit.cover)
                                      : const Icon(Icons.medical_services_outlined),
                                ),
                              ),
                              title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              subtitle: Text('${currencyFormat.format(item.price)} | Tồn: ${item.stockQuantity} ${item.unit}', style: const TextStyle(fontSize: 12, color: Colors.red)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                                    onPressed: () => _showAddEditDialog(product: item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                    onPressed: () => _onDelete(item),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),

          // Pagination bar
          if (_totalPages > 1)
            PaginationBar(
              currentPage: _currentPage,
              totalPages: _totalPages,
              onPageChanged: (page) => _loadProducts(page: page),
            ),
        ],
      ),
    );
  }

  void _showAddEditDialog({Product? product}) {
    final isEdit = product != null;
    final nameCtrl = TextEditingController(text: product?.name ?? '');
    final priceCtrl = TextEditingController(text: ProductRepository.formatPriceValue(product?.price));
    final origPriceCtrl = TextEditingController(text: ProductRepository.formatPriceValue(product?.originalPrice));
    final stockCtrl = TextEditingController(text: product?.stockQuantity.toString() ?? '10');
    final unitCtrl = TextEditingController(text: product?.unit ?? 'Hộp');
    final mfgCtrl = TextEditingController(text: product?.manufacturer ?? '');
    final descCtrl = TextEditingController(text: product?.description ?? '');
    int? catId = product?.categoryId ?? (_categories.isNotEmpty ? _categories.first.id : null);
    File? selectedImage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Sửa sản phẩm' : 'Thêm sản phẩm mới'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên sản phẩm *')),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: catId,
                  decoration: const InputDecoration(labelText: 'Danh mục *'),
                  items: _categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                  onChanged: (val) => setDialogState(() => catId = val),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá bán (VNĐ) *'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: origPriceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá gốc (VNĐ)'))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: stockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tồn kho *'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Đơn vị tính'))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: mfgCtrl, decoration: const InputDecoration(labelText: 'Nhà sản xuất')),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Mô tả chi tiết')),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (selectedImage != null)
                      ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.file(selectedImage!, width: 48, height: 48, fit: BoxFit.cover))
                    else if (product?.imageUrl != null && product!.imageUrl!.isNotEmpty)
                      ClipRRect(borderRadius: BorderRadius.circular(6), child: CachedNetworkImage(imageUrl: product.imageUrl!, width: 48, height: 48, fit: BoxFit.cover)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await Helper.pickImageDialog(context, title: 'Chọn ảnh sản phẩm từ ổ đĩa');
                          if (picked != null) {
                            setDialogState(() => selectedImage = picked);
                          }
                        },
                        icon: const Icon(Icons.drive_folder_upload, color: Color(0xFF00796B)),
                        label: Text(
                          selectedImage != null ? 'Đã chọn: ${selectedImage!.path.split(Platform.pathSeparator).last}' : 'Chọn file ảnh từ ổ đĩa...',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('HỦY')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final price = ProductRepository.parsePriceInput(priceCtrl.text) ?? 0;
                final origText = origPriceCtrl.text.trim();
                final origPrice = origText.isEmpty ? price : (ProductRepository.parsePriceInput(origText) ?? price);
                final stock = int.tryParse(stockCtrl.text.trim()) ?? 0;

                if (name.isEmpty || price <= 0 || catId == null) {
                  showMessage(ctx, 'Vui lòng điền đủ Tên, Giá bán và Danh mục!', isError: true);
                  return;
                }

                Map<String, dynamic> res;
                if (isEdit) {
                  res = await ProductRepository.updateProduct(
                    id: product.id,
                    name: name,
                    categoryId: catId!,
                    price: price,
                    originalPrice: origPrice,
                    stockQuantity: stock,
                    unit: unitCtrl.text.trim(),
                    manufacturer: mfgCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    imageFile: selectedImage,
                  );
                } else {
                  res = await ProductRepository.addProduct(
                    name: name,
                    categoryId: catId!,
                    price: price,
                    originalPrice: origPrice,
                    stockQuantity: stock,
                    unit: unitCtrl.text.trim(),
                    manufacturer: mfgCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    imageFile: selectedImage,
                  );
                }

                if (res['success'] == true) {
                  Navigator.pop(ctx);
                  showMessage(context, res['message']);
                  _loadProducts(page: _currentPage);
                } else {
                  showMessage(ctx, res['message'], isError: true);
                }
              },
              child: const Text('LƯU'),
            ),
          ],
        ),
      ),
    );
  }

  void _onDelete(Product prod) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa sản phẩm'),
        content: Text('Bạn có chắc muốn xóa sản phẩm "${prod.name}"? Hệ thống sẽ kiểm tra xem sản phẩm đã có trong đơn hàng hay chưa.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('XÓA'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final res = await ProductRepository.deleteProduct(prod.id);
      if (mounted) {
        if (res['success'] == true) {
          showMessage(context, res['message']);
          _loadProducts(page: _currentPage);
        } else {
          // Báo lỗi nếu sản phẩm có trong đơn hàng (chuẩn theo yêu cầu)
          showMessage(context, res['message'], isError: true);
        }
      }
    }
  }
}
