import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../models/vendor_model.dart';

import 'vendor_form_page.dart';
import 'vendor_detail_page.dart';

class VendorsPage extends StatefulWidget {
  const VendorsPage({super.key});

  @override
  State<VendorsPage> createState() => _VendorsPageState();
}

class _VendorsPageState extends State<VendorsPage> {
  final DatabaseService _db = DatabaseService();
  List<Vendor> _vendors = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _db.getVendors();
    if (!mounted) return;
    setState(() {
      _vendors = items;
      _loading = false;
    });
  }

  Future<void> _confirmDelete(Vendor v) async {
    if (v.id == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar vendedor'),
        content: Text(
          '¿Seguro que deseas eliminar a "${v.name}"?\n\n'
              'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await _db.deleteVendor(v.id!);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // NO AppBar: lo maneja AppShell
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const VendorFormPage()),
          );
          _load();
        },
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _load,
        child: _vendors.isEmpty
            ? ListView(
          children: const [
            SizedBox(height: 80),
            Center(child: Text('No hay vendedores registrados')),
          ],
        )
            : ListView.builder(
          padding: const EdgeInsets.only(top: 12, bottom: 90),
          itemCount: _vendors.length,
          itemBuilder: (context, i) {
            final v = _vendors[i];
            return Card(
              elevation: 0,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: const Icon(Icons.badge),
                title: Text(
                  v.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Tel: ${v.phone}\n'
                      'Comisión: ${v.commissionPercent.toStringAsFixed(2)}%',
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VendorDetailPage(vendor: v),
                    ),
                  );
                },
                trailing: PopupMenuButton<String>(
                  onSelected: (val) {
                    if (val == 'delete') _confirmDelete(v);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Eliminar'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
