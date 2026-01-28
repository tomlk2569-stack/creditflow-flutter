import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../models/product_model.dart';
import 'product_form_page.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;
  List<Product> _products = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final items = await _db.getProducts();
    if (!mounted) return;
    setState(() {
      _products = items;
      _loading = false;
    });
  }

  Future<void> _openForm({Product? product}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductFormPage(product: product)),
    );
    _load();
  }

  Future<void> _deleteProduct(Product p) async {
    if (p.id == null) return;

    if (p.isCash) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El producto "Préstamo en efectivo" no se puede eliminar.')),
      );
      return;
    }

    final used = await _db.countCreditsByProduct(p.id!);
    if (used > 0) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('No se puede eliminar'),
          content: Text('Este producto ya fue usado en $used crédito(s).'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
          ],
        ),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text('¿Eliminar "${p.name}"?\n\nEsta acción no se puede deshacer.'),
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

    await _db.deleteProduct(p.id!);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // NO AppBar: lo maneja AppShell
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
        onRefresh: _load,
        child: _products.isEmpty
            ? ListView(
          children: const [
            SizedBox(height: 90),
            Center(child: Text('No hay productos registrados')),
          ],
        )
            : ListView.builder(
          padding: const EdgeInsets.only(top: 12, bottom: 90),
          itemCount: _products.length,
          itemBuilder: (context, i) {
            final p = _products[i];

            return Card(
              elevation: 0,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: Icon(p.isCash ? Icons.payments : Icons.inventory_2),
                title: Text(
                  p.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${p.category}\nPrecio: \$${p.salePrice.toStringAsFixed(2)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Text(
                        p.isCash ? 'CASH' : 'Stock: ${p.stock}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'edit') _openForm(product: p);
                        if (v == 'delete') _deleteProduct(p);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                      ],
                    ),
                  ],
                ),
                onTap: () => _openForm(product: p),
              ),
            );
          },
        ),
      ),
    );
  }
}
