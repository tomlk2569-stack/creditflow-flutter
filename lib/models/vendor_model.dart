class Vendor {
  final int? id;
  final String name;
  final String phone;
  final double commissionPercent; // % por defecto (editable en cada venta)

  Vendor({
    this.id,
    required this.name,
    required this.phone,
    required this.commissionPercent,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'commissionPercent': commissionPercent,
    };
  }

  factory Vendor.fromMap(Map<String, dynamic> map) {
    return Vendor(
      id: map['id'] as int?,
      name: map['name'] as String,
      phone: map['phone'] as String,
      commissionPercent: (map['commissionPercent'] as num).toDouble(),
    );
  }
}
