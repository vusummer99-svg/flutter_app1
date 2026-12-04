class CartItem {
  final int id;
  final int productId;
  final String name;
  final String? imageUrl;
  final double price;
  int quantity;
  final int stockQuantity;

  CartItem({
    required this.id,
    required this.productId,
    required this.name,
    this.imageUrl,
    required this.price,
    required this.quantity,
    this.stockQuantity = 99,
  });

  double get totalPrice => price * quantity;

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'] ?? json['productId'] ?? json['product_id'] ?? 0,
      productId: json['productId'] ?? json['product_id'] ?? json['id'] ?? 0,
      name: json['productName'] ?? json['product_name'] ?? json['name'] ?? '',
      imageUrl: json['productImage'] ?? json['product_image'] ?? json['productImageUrl'] ?? json['imageUrl'],
      price: (json['unitPrice'] ?? json['unit_price'] ?? json['price'] ?? 0).toDouble(),
      quantity: json['quantity'] ?? 1,
      stockQuantity: json['stockQuantity'] ?? 99,
    );
  }

  factory CartItem.fromMap(Map<String, dynamic> map) => CartItem.fromJson(map);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'productId': productId,
      'name': name,
      'imageUrl': imageUrl,
      'price': price,
      'quantity': quantity,
    };
  }
}
