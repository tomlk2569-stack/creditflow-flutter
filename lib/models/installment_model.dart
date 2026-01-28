class Installment {
  final int? id;
  final int creditId;
  final int number;
  final double amount;
  final String dueDate; // ISO string
  final String status; // 'pendiente' | 'mora' | 'pagada'
  final double lateFee; // mora manual
  final String? paidDate;

  Installment({
    this.id,
    required this.creditId,
    required this.number,
    required this.amount,
    required this.dueDate,
    this.status = 'pendiente',
    this.lateFee = 0,
    this.paidDate,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'creditId': creditId,
      'number': number,
      'amount': amount,
      'dueDate': dueDate,
      'status': status,
      'lateFee': lateFee,
      'paidDate': paidDate,
    };
  }

  factory Installment.fromMap(Map<String, dynamic> map) {
    return Installment(
      id: map['id'] as int?,
      creditId: map['creditId'] as int,
      number: map['number'] as int,
      amount: (map['amount'] as num).toDouble(),
      dueDate: map['dueDate'] as String,
      status: map['status'] as String,
      lateFee: (map['lateFee'] as num).toDouble(),
      paidDate: map['paidDate'] as String?,
    );
  }
}
