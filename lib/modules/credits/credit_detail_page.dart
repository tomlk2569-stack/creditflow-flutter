import 'package:flutter/material.dart';
import 'package:credit_flowflutter/services/database_service.dart';
import 'package:credit_flowflutter/models/credit_model.dart';
import 'package:credit_flowflutter/models/client_model.dart';
import 'package:credit_flowflutter/models/product_model.dart';
import 'package:credit_flowflutter/models/vendor_model.dart';
import 'package:credit_flowflutter/models/installment_model.dart';

class CreditDetailPage extends StatefulWidget {
  final Credit credit;

  const CreditDetailPage({super.key, required this.credit});

  @override
  State<CreditDetailPage> createState() => _CreditDetailPageState();
}

class _CreditDetailPageState extends State<CreditDetailPage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;

  Credit? _credit; // ✅ refrescado desde DB para mostrar status actualizado
  Client? _client;
  Product? _product;
  Vendor? _vendor;
  List<Installment> _installments = [];

  bool get _isCashLoan => (_product?.isCash ?? false);

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);

    final original = widget.credit;

    // ✅ refrescar el crédito desde DB (estado real)
    if (original.id != null) {
      _credit = await _db.getCreditById(original.id!);
    } else {
      _credit = original;
    }

    final c = _credit ?? original;

    // Cliente (puede ser null si venta a terceros)
    if (c.clientId != null) {
      _client = await _db.getClientById(c.clientId!);
    } else {
      _client = null;
    }

    // Producto
    _product = await _db.getProductById(c.productId);

    // Vendedor (puede ser null)
    if (c.vendorId != null) {
      _vendor = await _db.getVendorById(c.vendorId!);
    } else {
      _vendor = null;
    }

    // Cuotas
    if (c.id != null) {
      final inst = await _db.getInstallmentsByCredit(c.id!);

      // ✅ Para préstamo cash: NO aplicar mora automática (evita "interés" no deseado)
      if (!_isCashLoan) {
        await _applyGraceRule(inst);
      }

      _installments = await _db.getInstallmentsByCredit(c.id!);

      // ✅ refrescar estado del crédito después de posibles cambios
      _credit = await _db.getCreditById(c.id!);
    } else {
      _installments = [];
    }

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _applyGraceRule(List<Installment> items) async {
    final now = DateTime.now();

    for (final i in items) {
      if (i.status == 'pagada') continue;

      final due = DateTime.parse(i.dueDate);
      final moraFrom = due.add(const Duration(days: 2)); // gracia de 2 días

      if (now.isAfter(moraFrom) && i.status != 'mora') {
        await _db.setInstallmentStatusMora(i.id!);
      }
    }

    final id = _credit?.id ?? widget.credit.id;
    if (id != null) {
      await _db.recalcAndUpdateCreditStatus(id);
    }
  }

  Future<void> _markPaid(Installment i) async {
    await _db.markInstallmentPaid(i.id!);
    await _loadAll();
  }

  Future<void> _addLateFee(Installment i) async {
    // ✅ En préstamos cash no permitimos mora manual desde UI
    if (_isCashLoan) return;

    final controller = TextEditingController(text: i.lateFee.toStringAsFixed(2));

    final fee = await showDialog<double?>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Aplicar mora'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Monto de mora',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, double.tryParse(controller.text)),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );

    if (fee == null) return;
    await _db.setInstallmentLateFee(i.id!, fee);
    await _loadAll();
  }

  Color _statusColor(String s) {
    if (s == 'pagada') return Colors.green;
    if (s == 'mora') return Colors.red;
    return Colors.orange;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del crédito'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _summary(),
          const SizedBox(height: 16),
          const Text(
            'Cuotas',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_installments.isEmpty)
            const Card(
              elevation: 0,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('Este crédito no tiene cuotas generadas.'),
              ),
            )
          else
            ..._installments.map(_installmentCard).toList(),
        ],
      ),
    );
  }

  Widget _summary() {
    final c = _credit ?? widget.credit;

    final clientText = c.clientId == null
        ? 'Cliente: (venta a terceros / sin cliente)'
        : 'Cliente: ${_client?.name ?? 'Cliente #${c.clientId}'}';

    final productName = _product?.name ?? 'Producto #${c.productId}';
    final productText = _isCashLoan ? 'Tipo: PRÉSTAMO EN EFECTIVO' : 'Producto: $productName';

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(clientText, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(productText),
            if (!_isCashLoan) ...[
              if (_product != null) Text('Producto: $productName'),
            ],
            if (_vendor != null && !_isCashLoan) Text('Vendedor: ${_vendor!.name}'),
            if (_isCashLoan)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Nota: En préstamos no se aplica mora automática desde la app.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            const Divider(),
            Text(_isCashLoan ? 'Monto: \$${c.totalPrice.toStringAsFixed(2)}' : 'Total: \$${c.totalPrice.toStringAsFixed(2)}'),
            Text('Inicial: \$${c.downPayment.toStringAsFixed(2)}'),
            Text('Financiado: \$${c.financedAmount.toStringAsFixed(2)}'),
            Text('Cuota: \$${c.installmentAmount.toStringAsFixed(2)} • ${c.paymentType}'),
            Text('Estado: ${c.status.toUpperCase()}'),
          ],
        ),
      ),
    );
  }

  Widget _installmentCard(Installment i) {
    final color = _statusColor(i.status);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Cuota #${i.number} - \$${i.amount.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: color),
                  ),
                  child: Text(
                    i.status.toUpperCase(),
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Vence: ${i.dueDate.substring(0, 10)}'),
            Text('Mora: \$${i.lateFee.toStringAsFixed(2)}'),
            if (i.paidDate != null) Text('Pagada: ${i.paidDate!.substring(0, 10)}'),
            const SizedBox(height: 10),
            if (i.status != 'pagada')
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.check),
                      label: const Text('Pagar'),
                      onPressed: () => _markPaid(i),
                    ),
                  ),

                  // ✅ Mora solo para créditos normales (no cash)
                  if (!_isCashLoan) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.warning),
                        label: const Text('Mora'),
                        onPressed: () => _addLateFee(i),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}
