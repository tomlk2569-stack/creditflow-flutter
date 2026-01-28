// lib/models/product_model.dart
class Product {
  final int? id;
  final String name;
  final String category;
  final double salePrice;
  final int stock;

  /// ✅ NUEVO: 'physical' | 'cash'
  final String type;

  Product({
    this.id,
    required this.name,
    required this.category,
    required this.salePrice,
    this.stock = 0,
    this.type = 'physical',
  });

  bool get isCash => type == 'cash';
  bool get isPhysical => type != 'cash';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'salePrice': salePrice,
      'stock': stock,
      'type': type,
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as int?,
      name: map['name'] as String,
      category: map['category'] as String,
      salePrice: (map['salePrice'] as num).toDouble(),
      stock: (map['stock'] as int?) ?? 0,
      type: (map['type'] as String?) ?? 'physical',
    );
  }
}
