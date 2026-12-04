class Product {
  final int id;
  final int categoryId;
  final String name;
  final String? imageUrl;
  final double price;
  final double originalPrice;
  final String? description;
  final int stockQuantity;
  final String? unit;
  final String? manufacturer;
  final String? categoryName;

  Product({
    required this.id,
    required this.categoryId,
    required this.name,
    this.imageUrl,
    required this.price,
    this.originalPrice = 0.0,
    this.description,
    this.stockQuantity = 0,
    this.unit = 'Hộp',
    this.manufacturer,
    this.categoryName,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? 0,
      categoryId: json['categoryId'] ?? 0,
      name: json['name'] ?? '',
      imageUrl: json['imageUrl'],
      price: (json['price'] ?? 0).toDouble(),
      originalPrice: (json['originalPrice'] ?? json['price'] ?? 0).toDouble(),
      description: json['description'],
      stockQuantity: json['stockQuantity'] ?? 0,
      unit: json['unit'] ?? 'Hộp',
      manufacturer: json['manufacturer'],
      categoryName: json['categoryName'],
    );
  }

  factory Product.fromMap(Map<String, dynamic> map) => Product.fromJson(map);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'categoryId': categoryId,
      'name': name,
      'imageUrl': imageUrl,
      'price': price,
      'originalPrice': originalPrice,
      'description': description,
      'stockQuantity': stockQuantity,
      'unit': unit,
      'manufacturer': manufacturer,
    };
  }
}
