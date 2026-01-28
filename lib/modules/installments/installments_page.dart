import 'package:flutter/material.dart';
import 'package:credit_flowflutter/services/database_service.dart';
import 'package:credit_flowflutter/models/installment_model.dart';
import 'package:credit_flowflutter/models/credit_model.dart';
import 'package:credit_flowflutter/models/client_model.dart';
import 'package:credit_flowflutter/models/product_model.dart';
import 'package:credit_flowflutter/modules/credits/credit_detail_page.dart';

enum InstallmentsFilter { today, overdue, mora }

class InstallmentsPage extends StatefulWidget {
  final InstallmentsFilter filter;

  const InstallmentsPage({super.key, required this.filter});

  @override
  State<InstallmentsPage> createState() => _InstallmentsPageState();
}

class _InstallmentsPageState extends State<InstallmentsPage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;

  List<Installment> _items = [];

  Map<int, Credit> _creditsById = {};
  Map<int, Client> _clientsById = {};
  Map<int, Product> _productsById = {};

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _title() {
    switch (widget.filter) {
      case InstallmentsFilter.today:
        return 'Cobrar hoy';
      case InstallmentsFilter.overdue:
        return 'Vencidas';
      case InstallmentsFilter.mora:
        return 'En mora';
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final all = await _db.getAllInstallments(); // lo crearemos en DatabaseService abajo
    final credits = await _db.getCredits();
    final clients = await _db.getClients();
    final products = await _db.getProducts();

    _creditsById = {for (final c in credits) (c.id ?? -1): c};
    _clientsById = {for (final c in clients) (c.id ?? -1): c};
    _productsById = {for (final p in products) (p.id ?? -1): p};

    final today = _dateOnly(DateTime.now());
    final todayStr = today.toIso8601String().substring(0, 10);

    List<Installment> filtered = [];

    for (final i in all) {
      if (i.status == 'pagada') continue;

      final dueStr = i.dueDate.substring(0, 10);

      if (widget.filter == InstallmentsFilter.today) {
        if (dueStr == todayStr) filtered.add(i);
      } else if (widget.filter == InstallmentsFilter.overdue) {
        if (i.status == 'pendiente' && dueStr.compareTo(todayStr) < 0) {
          filtered.add(i);
        }
      } else if (widget.filter == InstallmentsFilter.mora) {
        if (i.status == 'mora') filtered.add(i);
      }
    }

    // Ordenar: primero las más urgentes (más viejas)
    filtered.sort((a, b) => a.dueDate.compareTo(b.dueDate));

    if (!mounted) return;
    setState(() {
      _items = filtered;
      _loading = false;
    });
  }

  Future<void> _openCreditDetail(int creditId) async {
    final credit = _creditsById[creditId];
    if (credit == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Crédito no encontrado')),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreditDetailPage(credit: credit)),
    );
    _load();
  }

  Color _statusColor(String s) {
    if (s == 'mora') return Colors.red;
    return Colors.orange;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_title()),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refrescar',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          )
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
          ? const Center(child: Text('No hay registros'))
          : RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 16),
          itemCount: _items.length,
          itemBuilder: (context, index) {
            final i = _items[index];
            final credit = _creditsById[i.creditId];
            final client = (credit == null)
                ? null
                : _clientsById[credit.clientId];
            final product = (credit == null)
                ? null
                : _productsById[credit.productId];

            final clientName = client?.name ?? 'Cliente';
            final productName = product?.name ?? 'Producto';
            final due = i.dueDate.substring(0, 10);
            final total = i.amount + i.lateFee;

            return Card(
              margin: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 6),
              elevation: 0,
              child: ListTile(
                leading: CircleAvatar(
                  child: Text('${i.number}'),
                ),
                title: Text(
                  '$clientName • $productName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Vence: $due\n'
                      'Monto: \$${total.toStringAsFixed(2)} (Cuota \$${i.amount.toStringAsFixed(2)} + Mora \$${i.lateFee.toStringAsFixed(2)})',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _statusColor(i.status).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _statusColor(i.status)),
                  ),
                  child: Text(
                    i.status.toUpperCase(),
                    style: TextStyle(
                      color: _statusColor(i.status),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                onTap: () => _openCreditDetail(i.creditId),
              ),
            );
          },
        ),
      ),
    );
  }
}
