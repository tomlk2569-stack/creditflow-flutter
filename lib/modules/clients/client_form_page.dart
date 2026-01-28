import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../models/client_model.dart';

class ClientFormPage extends StatefulWidget {
  final Client? client; // si viene, es editar

  ClientFormPage({super.key, this.client}); // sin const, como prefieres

  @override
  State<ClientFormPage> createState() => _ClientFormPageState();
}

class _ClientFormPageState extends State<ClientFormPage> {
  final DatabaseService _db = DatabaseService();
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  bool _saving = false;

  bool get _isEdit => widget.client != null;

  @override
  void initState() {
    super.initState();
    final c = widget.client;
    if (c != null) {
      _nameController.text = c.name;
      _phoneController.text = c.phone;
      _addressController.text = c.address;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      if (_isEdit) {
        final updated = Client(
          id: widget.client!.id,
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          address: _addressController.text.trim(),
        );

        // IMPORTANTE: debes tener este método en DatabaseService.
        // Si no lo tienes, dímelo y te paso DatabaseService completo.
        await _db.updateClient(updated);
      } else {
        final created = Client(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          address: _addressController.text.trim(),
        );
        await _db.insertClient(created);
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
      // Los formularios sí llevan AppBar (no afecta el doble título del AppShell)
      appBar: AppBar(
        title: Text(_isEdit ? 'Editar cliente' : 'Nuevo cliente'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              _field(_nameController, 'Nombre completo', Icons.person),
              const SizedBox(height: 12),
              _field(
                _phoneController,
                'Teléfono',
                Icons.phone,
                keyboard: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              _field(_addressController, 'Dirección', Icons.home),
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
                      : (_isEdit ? 'Guardar cambios' : 'Guardar cliente')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
      TextEditingController c,
      String label,
      IconData icon, {
        TextInputType keyboard = TextInputType.text,
      }) {
    return TextFormField(
      controller: c,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
      ),
      validator: (v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
    );
  }
}
