import 'package:flutter/material.dart';
import '../../services/database_service.dart';
import '../../models/client_model.dart';
import '../../models/credit_model.dart';
import '../../models/product_model.dart';
import '../credits/credit_detail_page.dart';

class ClientDetailPage extends StatefulWidget {
  final Client client;

  const ClientDetailPage({super.key, required this.client});

  @override
  State<ClientDetailPage> createState() => _ClientDetailPageState();
}

class _ClientDetailPageState extends State<ClientDetailPage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;
  List<Credit> _credits = [];
  Map<int, Product> _productsById = {};

  int active = 0;
  int mora = 0;
  int finalizados = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Color _statusColor(String s) {
    if (s == 'finalizado') return Colors.green;
    if (s == 'mora') return Colors.red;
    return Colors.orange;
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final clientId = widget.client.id;
    if (clientId == null) {
      // No debería pasar si el cliente viene de DB, pero evitamos crash.
      if (!mounted) return;
      setState(() {
        _credits = [];
        active = mora = finalizados = 0;
        _productsById = {};
        _loading = false;
      });
      return;
    }

    // ✅ Ajustado al nombre real del método en DatabaseService
    final credits = await _db.getCreditsByClientId(clientId);

    final products = await _db.getProducts();
    final map = <int, Product>{};
    for (final p in products) {
      if (p.id != null) map[p.id!] = p;
    }
    _productsById = map;

    active = credits.where((c) => c.status == 'activo').length;
    mora = credits.where((c) => c.status == 'mora').length;
    finalizados = credits.where((c) => c.status == 'finalizado').length;

    if (!mounted) return;
    setState(() {
      _credits = credits;
      _loading = false;
    });
  }

  Future<void> _openCredit(Credit c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreditDetailPage(credit: c)),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.client;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del cliente'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.phone, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c.phone)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.home, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c.address)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _pill('Activos', active, Colors.orange, Icons.play_circle),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _pill('Mora', mora, Colors.red, Icons.report),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _pill('Finalizados', finalizados, Colors.green, Icons.check_circle),
                ),
              ],
            ),

            const SizedBox(height: 16),
            const Text(
              'Créditos del cliente',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),

            if (_credits.isEmpty)
              const Card(
                elevation: 0,
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('Este cliente no tiene créditos.'),
                ),
              )
            else
              ..._credits.map((cr) {
                final p = _productsById[cr.productId];
                final productName = p?.name ?? 'Producto eliminado';

                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      'Total: \$${cr.totalPrice.toStringAsFixed(2)} • '
                          'Cuota: \$${cr.installmentAmount.toStringAsFixed(2)}',
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: _statusColor(cr.status).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _statusColor(cr.status)),
                      ),
                      child: Text(
                        cr.status.toUpperCase(),
                        style: TextStyle(
                          color: _statusColor(cr.status),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    onTap: () => _openCredit(cr),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _pill(String label, int value, Color color, IconData icon) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 6),
            Text(
              '$value',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: color)),
          ],
        ),
      ),
    );
  }
}
