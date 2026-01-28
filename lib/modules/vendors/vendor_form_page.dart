import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../models/vendor_model.dart';

class VendorFormPage extends StatefulWidget {
  final Vendor? vendor; // si viene, es editar

  const VendorFormPage({super.key, this.vendor});

  @override
  State<VendorFormPage> createState() => _VendorFormPageState();
}

class _VendorFormPageState extends State<VendorFormPage> {
  final DatabaseService _db = DatabaseService();
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _commission = TextEditingController(text: '0');

  bool _saving = false;

  bool get _isEdit => widget.vendor != null;

  @override
  void initState() {
    super.initState();
    final v = widget.vendor;
    if (v != null) {
      _name.text = v.name;
      _phone.text = v.phone;
      _commission.text = v.commissionPercent.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _commission.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      final commission = double.parse(_commission.text);

      if (_isEdit) {
        final updated = Vendor(
          id: widget.vendor!.id,
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          commissionPercent: commission,
        );

        // IMPORTANTE: debes tener este método en DatabaseService.
        // Si no lo tienes, dímelo y te paso DatabaseService completo.
        await _db.updateVendor(updated);
      } else {
        final created = Vendor(
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          commissionPercent: commission,
        );
        await _db.insertVendor(created);
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $e')),
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Editar vendedor' : 'Nuevo vendedor'),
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
                  prefixIcon: Icon(Icons.badge),
                ),
                validator: (v) =>
                v == null || v.trim().isEmpty ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
                validator: (v) =>
                v == null || v.trim().isEmpty ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _commission,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Comisión %',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.percent),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
                  final n = double.tryParse(v);
                  if (n == null) return 'Valor inválido';
                  if (n < 0) return 'No puede ser negativo';
                  if (n > 100) return 'Máximo 100%';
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
                  label: Text(_saving
                      ? 'Guardando...'
                      : (_isEdit ? 'Guardar cambios' : 'Guardar vendedor')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
