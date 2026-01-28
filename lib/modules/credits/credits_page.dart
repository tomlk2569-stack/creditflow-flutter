import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../models/credit_model.dart';
import '../../models/client_model.dart';
import '../../models/product_model.dart';
import '../../models/vendor_model.dart';

import 'credit_form_page.dart';
import 'credit_detail_page.dart';

enum CreditFilter { all, active, mora, finished, dueToday, overdueInstallments }

class CreditsPage extends StatefulWidget {
  final CreditFilter initialFilter;

  const CreditsPage({
    super.key,
    this.initialFilter = CreditFilter.all,
  });

  @override
  State<CreditsPage> createState() => _CreditsPageState();
}

class _CreditsPageState extends State<CreditsPage> {
  final DatabaseService _db = DatabaseService();

  List<Credit> _credits = [];
  bool _isLoading = true;

  Map<int, Client> _clientsById = {};
  Map<int, Product> _productsById = {};
  Map<int, Vendor> _vendorsById = {};

  Map<int, int> _dueTodayByCredit = {};
  Map<int, int> _overdueByCredit = {};

  late CreditFilter _filter = widget.initialFilter;

  @override
  void didUpdateWidget(covariant CreditsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      setState(() => _filter = widget.initialFilter);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadCredits();
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _loadCredits() async {
    if (mounted) setState(() => _isLoading = true);

    final credits = await _db.getCredits();
    final clients = await _db.getClients();
    final products = await _db.getProducts();
    final vendors = await _db.getVendors();

    // precalcular cuotas hoy/vencidas por crédito
    final now = _dateOnly(DateTime.now());
    final dueToday = <int, int>{};
    final overdue = <int, int>{};

    final activeOrMora = credits.where((c) => c.status != 'finalizado').toList();
    for (final c in activeOrMora) {
      if (c.id == null) continue;
      final inst = await _db.getInstallmentsByCredit(c.id!);

      var t = 0;
      var o = 0;

      for (final i in inst) {
        if (i.status == 'pagada') continue;
        final due = _dateOnly(DateTime.parse(i.dueDate));
        if (due.isAtSameMomentAs(now)) t++;
        if (due.isBefore(now)) o++;
      }

      if (t > 0) dueToday[c.id!] = t;
      if (o > 0) overdue[c.id!] = o;
    }

    if (!mounted) return;

    setState(() {
      _credits = credits;
      _clientsById = {for (final c in clients) if (c.id != null) c.id!: c};
      _productsById = {for (final p in products) if (p.id != null) p.id!: p};
      _vendorsById = {for (final v in vendors) if (v.id != null) v.id!: v};
      _dueTodayByCredit = dueToday;
      _overdueByCredit = overdue;
      _isLoading = false;
    });
  }

  Future<void> _openNewCredit() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreditFormPage()),
    );
    _loadCredits();
  }

  Future<void> _openCreditDetail(Credit c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreditDetailPage(credit: c)),
    );
    _loadCredits();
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
    final vendor = (c.vendorId != null) ? _vendorsById[c.vendorId!] : null;
    return vendor != null ? 'Terceros: ${vendor.name}' : 'Venta a terceros';
  }

  String _productLabel(Credit c) {
    final p = _productsById[c.productId];
    if (p == null) return 'Producto #${c.productId}';
    if (p.isCash) return 'Préstamo en efectivo';
    return '${p.name} (${p.category})';
  }

  String _vendorLabel(Credit c) {
    if (c.vendorId == null) return 'Venta directa';
    final v = _vendorsById[c.vendorId!];
    return v != null ? 'Vendedor: ${v.name}' : 'Vendedor #${c.vendorId}';
  }

  List<Credit> get _filteredCredits {
    switch (_filter) {
      case CreditFilter.active:
        return _credits.where((c) => c.status == 'activo').toList();
      case CreditFilter.mora:
        return _credits.where((c) => c.status == 'mora').toList();
      case CreditFilter.finished:
        return _credits.where((c) => c.status == 'finalizado').toList();
      case CreditFilter.dueToday:
        return _credits.where((c) => c.id != null && (_dueTodayByCredit[c.id!] ?? 0) > 0).toList();
      case CreditFilter.overdueInstallments:
        return _credits.where((c) => c.id != null && (_overdueByCredit[c.id!] ?? 0) > 0).toList();
      case CreditFilter.all:
      default:
        return _credits;
    }
  }

  int _countByStatus(String status) => _credits.where((c) => c.status == status).length;

  Future<void> _deleteCredit(Credit c) async {
    if (c.id == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar crédito'),
        content: const Text('Vas a eliminar este crédito y todas sus cuotas.\n\nEsta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await _db.deleteCredit(c.id!);
    _loadCredits();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredCredits;

    return Scaffold(
      // NO AppBar: lo maneja AppShell
      floatingActionButton: FloatingActionButton(
        onPressed: _openNewCredit,
        child: const Icon(Icons.add),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _loadCredits,
        child: ListView(
          padding: const EdgeInsets.only(top: 12, bottom: 90),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _filtersHeader(),
            ),
            const SizedBox(height: 10),
            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 24),
                child: Center(
                  child: Text('No hay créditos para este filtro', style: TextStyle(fontSize: 16)),
                ),
              )
            else
              ...filtered.map(_creditCard),
          ],
        ),
      ),
    );
  }

  Widget _filtersHeader() {
    final total = _credits.length;
    final activos = _countByStatus('activo');
    final mora = _countByStatus('mora');
    final fin = _countByStatus('finalizado');

    final hoy = _dueTodayByCredit.values.fold<int>(0, (a, b) => a + b);
    final venc = _overdueByCredit.values.fold<int>(0, (a, b) => a + b);

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Resumen', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _miniStat('Total', total.toString(), Icons.receipt_long)),
                const SizedBox(width: 10),
                Expanded(child: _miniStat('Activos', activos.toString(), Icons.play_circle_outline)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _miniStat('Mora', mora.toString(), Icons.warning_amber_rounded)),
                const SizedBox(width: 10),
                Expanded(child: _miniStat('Finalizados', fin.toString(), Icons.check_circle_outline)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _miniStat('Cobrar hoy', hoy.toString(), Icons.today)),
                const SizedBox(width: 10),
                Expanded(child: _miniStat('Vencidas', venc.toString(), Icons.event_busy)),
              ],
            ),
            const SizedBox(height: 12),

            // Filtros sin overflow: scroll horizontal
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip(CreditFilter.all, 'Todos'),
                  const SizedBox(width: 8),
                  _filterChip(CreditFilter.active, 'Activos'),
                  const SizedBox(width: 8),
                  _filterChip(CreditFilter.mora, 'Mora'),
                  const SizedBox(width: 8),
                  _filterChip(CreditFilter.finished, 'Finalizados'),
                  const SizedBox(width: 8),
                  _filterChip(CreditFilter.dueToday, 'Cobrar hoy'),
                  const SizedBox(width: 8),
                  _filterChip(CreditFilter.overdueInstallments, 'Vencidas'),
                ],
              ),
            ),

            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  tooltip: 'Refrescar',
                  onPressed: _loadCredits,
                  icon: const Icon(Icons.refresh),
                ),
                const SizedBox(width: 6),
                Text('Mostrando: ${_filterLabel(_filter)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(CreditFilter f, String label) {
    final selected = _filter == f;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = f),
    );
  }

  String _filterLabel(CreditFilter f) {
    switch (f) {
      case CreditFilter.active:
        return 'Activos';
      case CreditFilter.mora:
        return 'En mora';
      case CreditFilter.finished:
        return 'Finalizados';
      case CreditFilter.dueToday:
        return 'Cobrar hoy';
      case CreditFilter.overdueInstallments:
        return 'Cuotas vencidas';
      case CreditFilter.all:
      default:
        return 'Todos';
    }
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

  Widget _creditCard(Credit c) {
    final statusColor = _statusColor(c.status);
    final who = _whoLabel(c);
    final product = _productLabel(c);
    final vendor = _vendorLabel(c);

    final id = c.id;
    final todayCount = (id != null) ? (_dueTodayByCredit[id] ?? 0) : 0;
    final overdueCount = (id != null) ? (_overdueByCredit[id] ?? 0) : 0;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.receipt_long),
        title: Text(
          who,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '$product\n$vendor\n'
              'Total: \$${c.totalPrice.toStringAsFixed(2)} • '
              'Cuota: \$${c.installmentAmount.toStringAsFixed(2)} • ${c.paymentType}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (todayCount > 0)
              _smallBadge('HOY $todayCount', Colors.blue),
            if (overdueCount > 0) ...[
              const SizedBox(width: 6),
              _smallBadge('V $overdueCount', Colors.orange),
            ],
            const SizedBox(width: 6),
            Container(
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
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteCredit(c),
            ),
          ],
        ),
        onTap: () => _openCreditDetail(c),
      ),
    );
  }

  Widget _smallBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11),
      ),
    );
  }
}
