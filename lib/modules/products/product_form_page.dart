import 'package:flutter/material.dart';
import 'package:credit_flowflutter/services/database_service.dart';
import 'package:credit_flowflutter/models/product_model.dart';

class ProductFormPage extends StatefulWidget {
  final Product? product; // si viene, es editar

  ProductFormPage({super.key, this.product});

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  final DatabaseService _db = DatabaseService();
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _category = TextEditingController();
  final _salePrice = TextEditingController();

  // ✅ NUEVO
  final _stock = TextEditingController(text: '0');

  bool _saving = false;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      _name.text = p.name;
      _category.text = p.category;
      _salePrice.text = p.salePrice.toStringAsFixed(2);
      _stock.text = p.stock.toString();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _salePrice.dispose();
    _stock.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final sale = double.parse(_salePrice.text);
    final stock = int.parse(_stock.text);

    if (_isEdit) {
      final updated = Product(
        id: widget.product!.id,
        name: _name.text.trim(),
        category: _category.text.trim(),
        salePrice: sale,
        stock: stock,
      );
      await _db.updateProduct(updated);
    } else {
      final created = Product(
        name: _name.text.trim(),
        category: _category.text.trim(),
        salePrice: sale,
        stock: stock,
      );
      await _db.insertProduct(created);
    }

    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Editar producto' : 'Nuevo producto'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.inventory_2),
                ),
                validator: (v) =>
                v == null || v.trim().isEmpty ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _category,
                decoration: const InputDecoration(
                  labelText: 'Categoría',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.category),
                ),
                validator: (v) =>
                v == null || v.trim().isEmpty ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _salePrice,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Precio de venta',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.attach_money),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
                  final n = double.tryParse(v);
                  if (n == null) return 'Valor inválido';
                  if (n <= 0) return 'Debe ser mayor que 0';
                  return null;
                },
              ),

              const SizedBox(height: 12),

              // ✅ NUEVO: stock
              TextFormField(
                controller: _stock,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Stock (existencia)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.warehouse),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
                  final n = int.tryParse(v);
                  if (n == null) return 'Valor inválido';
                  if (n < 0) return 'No puede ser negativo';
                  return null;
                },
              ),

              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.save),
                  label: Text(_saving ? 'Guardando...' : 'Guardar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
