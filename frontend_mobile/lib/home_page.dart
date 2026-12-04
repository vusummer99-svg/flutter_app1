import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'category.dart';
import 'category_repository.dart';
import 'product.dart';
import 'product_repository.dart';
import 'cart_repository.dart';
import 'member_repository.dart';
import 'session_helper.dart';
import 'helper.dart';
import 'pagination_bar.dart';
import 'config/api_constants.dart';

class HomePage extends StatefulWidget {
  final String title;
  const HomePage({super.key, required this.title});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Category> _categories = [];
  int? _categoryId;
  List<Product> _products = [];
  List<Product> _latestProducts = [];
  bool _isLoading = false;
  int _cartCount = 0;
  String? _memberId;
  String? _email;
  String? _role;
  String? _fullName;
  String? _avatarUrl;

  // Pagination state
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalCount = 0;

  // Search state
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _loadCategories();
    _loadProducts();
    _loadLatestProducts();
    _loadCartCount();
  }

  Future<void> _loadCartCount() async {
    final cart = await CartRepository.getCart();
    if (mounted) {
      setState(() => _cartCount = cart.fold(0, (sum, item) => sum + item.quantity));
    }
  }

  Future<void> _loadLatestProducts() async {
    final latest = await ProductRepository.getLatestProducts();
    if (mounted) {
      setState(() => _latestProducts = latest);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final mId = await SessionHelper.memberId;
    final eml = await SessionHelper.email;
    final rl = await SessionHelper.role;
    final name = await SessionHelper.fullName;
    final avatar = await SessionHelper.avatarUrl;
    if (mounted) {
      setState(() {
        _memberId = mId;
        _email = eml;
        _role = rl;
        _fullName = (name != null && name.isNotEmpty) ? name : ((eml != null && eml.isNotEmpty) ? eml : null);
        _avatarUrl = avatar;
      });
    }

    // Refresh profile in background to get latest avatar
    if (mId != null && mId.isNotEmpty) {
      final profile = await MemberRepository.getProfile();
      if (profile != null && mounted) {
        setState(() {
          _fullName = profile.fullName.isNotEmpty ? profile.fullName : _fullName;
          _avatarUrl = profile.avatarUrl;
        });
      }
    }
  }

  Future<void> _loadCategories() async {
    final data = await CategoryRepository.getCategories();
    if (mounted) {
      setState(() {
        _categories = data;
      });
    }
  }

  Future<void> _loadProducts({int page = 1}) async {
    setState(() => _isLoading = true);
    final result = await ProductRepository.getProducts(
      categoryId: _categoryId,
      search: _searchController.text.trim(),
      pageIndex: page,
      pageSize: 8,
    );
    if (mounted) {
      setState(() {
        _products = result.items;
        _currentPage = result.pageIndex;
        _totalPages = result.totalPages;
        _totalCount = result.totalCount;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00796B);
    final isAdmin = _role != null && (_role!.toLowerCase() == 'admin' || _role == '1');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            tooltip: 'Menu hệ thống',
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: 'Tìm kiếm thuốc, thiết bị y tế...',
                  hintStyle: TextStyle(color: Colors.white70),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _loadProducts(page: 1),
              )
            : Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                if (_isSearching) {
                  _isSearching = false;
                  _searchController.clear();
                  _loadProducts(page: 1);
                } else {
                  _isSearching = true;
                }
              });
            },
          ),
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart),
                tooltip: 'Giỏ hàng',
                onPressed: _onCart,
              ),
              if (_cartCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    child: Text(
                      '$_cartCount',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
          // User Login Action (khi chưa đăng nhập)
          if (_memberId == null || _memberId!.isEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.18),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.login, size: 18),
                label: const Text('Đăng nhập', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                onPressed: _onLogin,
              ),
            ),
        ],
      ),
      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(color: primaryColor),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                backgroundImage: (_avatarUrl != null && _avatarUrl!.trim().isNotEmpty)
                    ? NetworkImage(ApiConstants.resolveImageUrl(_avatarUrl)) as ImageProvider
                    : null,
                onBackgroundImageError: (_avatarUrl != null && _avatarUrl!.trim().isNotEmpty) ? (_, __) {} : null,
                child: (_avatarUrl == null || _avatarUrl!.trim().isEmpty)
                    ? Text(
                        (_fullName != null && _fullName!.isNotEmpty)
                            ? _fullName![0].toUpperCase()
                            : ((_memberId != null && _memberId!.isNotEmpty) ? 'U' : '?'),
                        style: const TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 24),
                      )
                    : null,
              ),
              accountName: Row(
                children: [
                  Expanded(
                    child: Text(
                      (_fullName != null && _fullName!.isNotEmpty)
                          ? _fullName!
                          : ((_memberId != null && _memberId!.isNotEmpty) ? 'Thành viên' : 'Khách vãng lai'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_memberId != null && _memberId!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isAdmin ? Colors.redAccent : Colors.teal.shade200,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isAdmin ? 'ADMIN' : 'MEMBER',
                        style: TextStyle(
                          color: isAdmin ? Colors.white : Colors.teal.shade900,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              accountEmail: Text(
                (_email != null && _email!.isNotEmpty)
                    ? _email!
                    : ((_memberId != null && _memberId!.isNotEmpty) ? 'Đã đăng nhập' : 'Chưa đăng nhập'),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (_memberId == null || _memberId!.isEmpty) ...[
                    ListTile(
                      leading: const Icon(Icons.login, color: primaryColor),
                      title: const Text('Đăng nhập'),
                      onTap: () {
                        Navigator.pop(context); // Close drawer before navigating
                        _onLogin();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.person_add, color: primaryColor),
                      title: const Text('Đăng ký tài khoản'),
                      onTap: () {
                        Navigator.pop(context); // Close drawer before navigating
                        _onRegister();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.shopping_bag_outlined, color: primaryColor),
                      title: const Text('Giỏ hàng'),
                      onTap: () {
                        Navigator.pop(context);
                        _onCart();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.receipt_long, color: primaryColor),
                      title: const Text('Đơn hàng'),
                      onTap: () {
                        Navigator.pop(context);
                        _onInvoice(myOrdersOnly: true);
                      },
                    ),
                    const Divider(),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Text('TIỆN ÍCH MỞ RỘNG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                    ),
                    ListTile(
                      leading: const Icon(Icons.map, color: Color(0xFF00A86B)),
                      title: const Text('Bản đồ Dẫn đường & Định vị'),
                      subtitle: const Text('Chạm bản đồ dẫn đường đến tiệm thuốc', style: TextStyle(fontSize: 11)),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, '/map');
                      },
                    ),
                  ] else ...[
                    ListTile(
                      leading: const Icon(Icons.account_circle, color: primaryColor),
                      title: const Text('Hồ sơ & Sức khỏe'),
                      onTap: () {
                        Navigator.pop(context);
                        _onProfile();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.shopping_bag_outlined, color: primaryColor),
                      title: const Text('Giỏ hàng'),
                      onTap: () {
                        Navigator.pop(context);
                        _onCart();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.receipt_long, color: primaryColor),
                      title: const Text('Đơn hàng của tôi'),
                      onTap: () {
                        Navigator.pop(context);
                        _onInvoice(myOrdersOnly: true);
                      },
                    ),
                    if (isAdmin) ...[
                      const Divider(),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: Text('QUẢN TRỊ VIÊN (ADMIN)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                      ),
                      ListTile(
                        leading: const Icon(Icons.receipt_long, color: Colors.orange),
                        title: const Text('Quản lý đơn hàng'),
                        onTap: () {
                          Navigator.pop(context);
                          _onInvoice(myOrdersOnly: false);
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.category, color: Colors.indigo),
                        title: const Text('Quản lý danh mục'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.pushNamed(context, '/category');
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.inventory_2, color: Colors.teal),
                        title: const Text('Quản lý sản phẩm'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.pushNamed(context, '/productManage');
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.admin_panel_settings, color: Colors.deepPurple),
                        title: const Text('Quản lý thành viên (Member)'),
                        onTap: () {
                          Navigator.pop(context);
                          _onMember();
                        },
                      ),
                    ],
                    const Divider(),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Text('TIỆN ÍCH MỞ RỘNG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                    ),
                    ListTile(
                      leading: const Icon(Icons.map, color: Color(0xFF00A86B)),
                      title: const Text('Bản đồ Dẫn đường & Định vị'),
                      subtitle: const Text('Chạm bản đồ dẫn đường đến tiệm thuốc', style: TextStyle(fontSize: 11)),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(context, '/map');
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.logout, color: Colors.red),
                      title: const Text('Đăng xuất'),
                      onTap: () {
                        Navigator.pop(context);
                        _onLogout();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Categories bar (ChoiceChip)
          if (_categories.isNotEmpty)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Tất cả'),
                      selected: _categoryId == null,
                      selectedColor: primaryColor.withOpacity(0.2),
                      onSelected: (val) {
                        setState(() => _categoryId = null);
                        _loadProducts(page: 1);
                      },
                    ),
                    const SizedBox(width: 8),
                    ..._categories.map((c) {
                      final isSel = _categoryId == c.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          label: Text(c.name),
                          selected: isSel,
                          selectedColor: primaryColor.withOpacity(0.2),
                          onSelected: (val) {
                            setState(() => _categoryId = val ? c.id : null);
                            _loadProducts(page: 1);
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

          // Latest products section
          if (_latestProducts.isNotEmpty && _categoryId == null && _searchController.text.isEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
              child: Row(
                children: [
                  Icon(Icons.new_releases, color: Colors.orange, size: 20),
                  SizedBox(width: 6),
                  Text('Sản phẩm mới nhất', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ],
              ),
            ),
            SizedBox(
              height: 140,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _latestProducts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final item = _latestProducts[idx];
                  return InkWell(
                    onTap: () => _onDetails(item.id),
                    child: Container(
                      width: 120,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                                ? CachedNetworkImage(imageUrl: item.imageUrl!, fit: BoxFit.cover, width: double.infinity)
                                : const Icon(Icons.medical_services_outlined),
                          ),
                          const SizedBox(height: 4),
                          Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                          Text(currencyFormat.format(item.price), style: const TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Header count & Quick navigation
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Danh sách sản phẩm ($_totalCount)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                if (_totalPages > 1)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Trang $_currentPage/$_totalPages', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      IconButton(
                        icon: const Icon(Icons.chevron_left, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _currentPage > 1 ? () => _loadProducts(page: _currentPage - 1) : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _currentPage < _totalPages ? () => _loadProducts(page: _currentPage + 1) : null,
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Products Grid
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _products.isEmpty
                    ? const Center(child: Text('Không tìm thấy sản phẩm nào.'))
                    : GridView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.68,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: _products.length,
                        itemBuilder: (context, idx) {
                          final item = _products[idx];
                          return Card(
                            elevation: 1.5,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            child: InkWell(
                              onTap: () => _onDetails(item.id),
                              borderRadius: BorderRadius.circular(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                      child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                                          ? CachedNetworkImage(
                                              imageUrl: item.imageUrl!,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              errorWidget: (_, __, ___) => const Center(
                                                child: Icon(Icons.medical_services_outlined, size: 40, color: primaryColor),
                                              ),
                                            )
                                          : const Center(
                                              child: Icon(Icons.medical_services_outlined, size: 40, color: primaryColor),
                                            ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          currencyFormat.format(item.price),
                                          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                        const SizedBox(height: 6),
                                        SizedBox(
                                          width: double.infinity,
                                          height: 30,
                                          child: ElevatedButton.icon(
                                            onPressed: () => _onAddToCart(item),
                                            label: const Text('Thêm giỏ', style: TextStyle(fontSize: 11)),
                                            icon: const Icon(Icons.add_shopping_cart, size: 14),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: primaryColor,
                                              foregroundColor: Colors.white,
                                              padding: EdgeInsets.zero,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),

          // Pagination Bar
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

  void _onDetails(int id) async {
    await Navigator.pushNamed(context, '/details', arguments: id);
  }

  void _onAddToCart(Product p) async {
    await CartRepository.addToCart(p.id, p.name, p.price, p.imageUrl, 1);
    await _loadCartCount();
    if (mounted) {
      showMessage(context, 'Đã thêm "${p.name}" vào giỏ hàng!');
    }
  }

  void _onCart() async {
    await Navigator.pushNamed(context, '/cart');
    _loadCartCount();
  }

  void _onInvoice({bool myOrdersOnly = false}) async {
    if (_memberId == null || _memberId!.isEmpty) {
      final res = await Navigator.pushNamed(context, '/login');
      await _loadSession();
      if (res == true && mounted) {
        Navigator.pushNamed(context, '/invoice', arguments: {'myOrdersOnly': myOrdersOnly});
      }
      return;
    }
    await Navigator.pushNamed(context, '/invoice', arguments: {'myOrdersOnly': myOrdersOnly});
  }

  void _onMember() async {
    await Navigator.pushNamed(context, '/member');
  }

  void _onProfile() async {
    await Navigator.pushNamed(context, '/profile');
    await _loadSession();
  }

  void _onLogin() async {
    final res = await Navigator.pushNamed(context, '/login');
    await _loadSession();
    _loadProducts();
    await _loadCartCount();
    if (res == true && mounted) {
      showMessage(context, 'Đăng nhập thành công! Chào mừng ${_fullName ?? ''}');
    }
  }

  void _onRegister() async {
    await Navigator.pushNamed(context, '/register');
    await _loadSession();
    _loadProducts();
    await _loadCartCount();
    if (mounted && _memberId != null && _memberId!.isNotEmpty) {
      showMessage(context, 'Chào mừng ${_fullName ?? ''}');
    }
  }

  void _onLogout() async {
    await MemberRepository.logout();
    await _loadSession();
    await _loadCartCount();
    if (mounted) {
      showMessage(context, 'Đã đăng xuất tài khoản.');
    }
  }
}
