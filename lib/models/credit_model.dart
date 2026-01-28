// lib/models/credit_model.dart
class Credit {
  final int? id;

  /// Puede ser null cuando es venta por vendedor (terceros).
  final int? clientId;

  final int productId;

  /// Puede ser null si es venta directa sin vendedor.
  /// En venta a terceros, este vendorId es el responsable.
  final int? vendorId;

  final double totalPrice;
  final double downPayment;
  final double financedAmount;

  final double installmentAmount;
  final int installmentsCount;

  /// 'semanal' | 'quincenal' (según tu UI)
  final String paymentType;

  /// Porcentaje de comisión aplicado (solo si aplica).
  final double vendorCommissionPercent;

  /// Monto de comisión calculado.
  final double vendorCommissionAmount;

  /// Fecha de inicio del crédito (ISO string).
  final String startDate;

  /// Día del mes de vencimiento (1..31)
  final int dueDay;

  /// "activo", "mora", "finalizado"
  final String status;

  Credit({
    this.id,
    required this.clientId,
    required this.productId,
    required this.vendorId,
    required this.totalPrice,
    required this.downPayment,
    required this.financedAmount,
    required this.installmentAmount,
    required this.installmentsCount,
    required this.paymentType,
    required this.vendorCommissionPercent,
    required this.vendorCommissionAmount,
    required this.startDate,
    required this.dueDay,
    required this.status,
  });

  Credit copyWith({
    int? id,
    int? clientId,
    int? productId,
    int? vendorId,
    double? totalPrice,
    double? downPayment,
    double? financedAmount,
    double? installmentAmount,
    int? installmentsCount,
    String? paymentType,
    double? vendorCommissionPercent,
    double? vendorCommissionAmount,
    String? startDate,
    int? dueDay,
    String? status,
  }) {
    return Credit(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      productId: productId ?? this.productId,
      vendorId: vendorId ?? this.vendorId,
      totalPrice: totalPrice ?? this.totalPrice,
      downPayment: downPayment ?? this.downPayment,
      financedAmount: financedAmount ?? this.financedAmount,
      installmentAmount: installmentAmount ?? this.installmentAmount,
      installmentsCount: installmentsCount ?? this.installmentsCount,
      paymentType: paymentType ?? this.paymentType,
      vendorCommissionPercent: vendorCommissionPercent ?? this.vendorCommissionPercent,
      vendorCommissionAmount: vendorCommissionAmount ?? this.vendorCommissionAmount,
      startDate: startDate ?? this.startDate,
      dueDay: dueDay ?? this.dueDay,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clientId': clientId,
      'productId': productId,
      'vendorId': vendorId,
      'totalPrice': totalPrice,
      'downPayment': downPayment,
      'financedAmount': financedAmount,
      'installmentAmount': installmentAmount,
      'installmentsCount': installmentsCount,
      'paymentType': paymentType,
      'vendorCommissionPercent': vendorCommissionPercent,
      'vendorCommissionAmount': vendorCommissionAmount,
      'startDate': startDate,
      'dueDay': dueDay,
      'status': status,
    };
  }

  factory Credit.fromMap(Map<String, dynamic> map) {
    return Credit(
      id: map['id'] as int?,
      clientId: map['clientId'] as int?,
      productId: map['productId'] as int,
      vendorId: map['vendorId'] as int?,
      totalPrice: (map['totalPrice'] as num).toDouble(),
      downPayment: (map['downPayment'] as num).toDouble(),
      financedAmount: (map['financedAmount'] as num).toDouble(),
      installmentAmount: (map['installmentAmount'] as num).toDouble(),
      installmentsCount: map['installmentsCount'] as int,
      paymentType: map['paymentType'] as String,
      vendorCommissionPercent: (map['vendorCommissionPercent'] as num).toDouble(),
      vendorCommissionAmount: (map['vendorCommissionAmount'] as num).toDouble(),
      startDate: map['startDate'] as String,
      dueDay: map['dueDay'] as int,
      status: map['status'] as String,
    );
  }
}
