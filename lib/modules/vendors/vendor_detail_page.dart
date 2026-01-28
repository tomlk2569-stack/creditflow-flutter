import 'package:flutter/material.dart';

import '../../services/database_service.dart';

import '../../models/vendor_model.dart';
import '../../models/credit_model.dart';
import '../../models/client_model.dart';
import '../../models/product_model.dart';

import '../credits/credit_detail_page.dart';

class VendorDetailPage extends StatefulWidget {
  final Vendor vendor;

  const VendorDetailPage({super.key, required this.vendor});

  @override
  State<VendorDetailPage> createState() => _VendorDetailPageState();
}

class _VendorDetailPageState extends State<VendorDetailPage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;

  Vendor? _vendor;
  List<Credit> _credits = [];

  Map<int, Client> _clientsById = {};
  Map<int, Product> _productsById = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    if (mounted) setState(() => _loading = true);

    final vendorId = widget.vendor.id;
    if (vendorId == null) {
      if (!mounted) return;
      setState(() {
        _vendor = widget.vendor;
        _credits = [];
        _loading = false;
      });
      return;
    }

    // Refrescar vendedor (por si cambió comisión/teléfono)
    final freshVendor = await _db.getVendorById(vendorId);

    // Traer todo y filtrar por vendorId (así no dependemos de métodos nuevos en DB)
    final allCredits = await _db.getCredits();
    final vendorCredits = allCredits.where((c) => c.vendorId == vendorId).toList();

    final clients = await _db.getClients();
    final products = await _db.getProducts();

    if (!mounted) return;
    setState(() {
      _vendor = freshVendor ?? widget.vendor;
      _credits = vendorCredits;
      _clientsById = {for (final c in clients) if (c.id != null) c.id!: c};
      _productsById = {for (final p in products) if (p.id != null) p.id!: p};
      _loading = false;
    });
  }

  Future<void> _openCredit(Credit c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreditDetailPage(credit: c)),
    );
    // Al volver, refrescamos por si cambió estado/cuotas
    _loadAll();
  }

  Color _statusColor(String s) {
    if (s == 'finalizado') return Colors.green;
    if (s == 'mora') return Colors.red;
    return Colors.orange;
  }

  String _whoLabel(Credit c) {
    if (c.clientId != null) {
      final client = _clientsById[c.clientId!];
      return client?.name ?? 'Cliente #${c.clientId}';
    }
    return 'Venta a terceros';
  }

  String _productLabel(Credit c) {
    final p = _productsById[c.productId];
    if (p == null) return 'Producto #${c.productId}';
    if (p.isCash) return 'Préstamo en efectivo';
    return '${p.name} (${p.category})';
  }

  @override
  Widget build(BuildContext context) {
    final v = _vendor ?? widget.vendor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del vendedor'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refrescar',
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _headerCard(v),
            const SizedBox(height: 16),
            const Text(
              'Ventas realizadas',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_credits.isEmpty)
              const Card(
                elevation: 0,
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('Este vendedor no tiene créditos asociados.'),
                ),
              )
            else
              ..._credits.map(_creditTile).toList(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _headerCard(Vendor v) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              v.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text('Tel: ${v.phone}'),
            const SizedBox(height: 4),
            Text('Comisión: ${v.commissionPercent.toStringAsFixed(2)}%'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _miniStat('Total', _credits.length.toString(), Icons.receipt_long),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _miniStat(
                    'Activos',
                    _credits.where((c) => c.status == 'activo').length.toString(),
                    Icons.play_circle_outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _miniStat(
                    'Mora',
                    _credits.where((c) => c.status == 'mora').length.toString(),
                    Icons.warning_amber_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _miniStat(
                    'Finalizados',
                    _credits.where((c) => c.status == 'finalizado').length.toString(),
                    Icons.check_circle_outline,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 10),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _creditTile(Credit c) {
    final statusColor = _statusColor(c.status);

    final who = _whoLabel(c);
    final product = _productLabel(c);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.receipt_long),
        title: Text(
          who,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '$product\n'
              'Total: \$${c.totalPrice.toStringAsFixed(2)} • '
              'Cuota: \$${c.installmentAmount.toStringAsFixed(2)} • ${c.paymentType}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: statusColor),
          ),
          child: Text(
            c.status.toUpperCase(),
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        // ✅ ESTE ES EL FIX: ahora sí navega al detalle del crédito
        onTap: () => _openCredit(c),
      ),
    );
  }
}
