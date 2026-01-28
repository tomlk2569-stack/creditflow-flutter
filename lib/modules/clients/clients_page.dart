import 'package:flutter/material.dart';

import '../../services/database_service.dart';
import '../../models/client_model.dart';

import 'client_form_page.dart';
import 'client_detail_page.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;
  List<Client> _clients = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final clients = await _db.getClients();
    if (!mounted) return;
    setState(() {
      _clients = clients;
      _loading = false;
    });
  }

  Future<void> _delete(Client c) async {
    if (c.id == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text('¿Eliminar a "${c.name}"?\n\nEsta acción no se puede deshacer.'),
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
    await _db.deleteClient(c.id!);
    _load();
  }

  Future<void> _openForm({Client? client}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ClientFormPage(client: client)),
    );
    _load();
  }

  Future<void> _openDetail(Client c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ClientDetailPage(client: c)),
    );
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
        child: _clients.isEmpty
            ? ListView(
          children: const [
            SizedBox(height: 90),
            Center(child: Text('No hay clientes registrados')),
          ],
        )
            : ListView.builder(
          padding: const EdgeInsets.only(top: 12, bottom: 90),
          itemCount: _clients.length,
          itemBuilder: (context, index) {
            final c = _clients[index];
            return Card(
              elevation: 0,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: const Icon(Icons.person),
                title: Text(
                  c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${c.phone}\n${c.address}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
                onTap: () => _openDetail(c),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') _openForm(client: c);
                    if (v == 'delete') _delete(c);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Editar')),
                    PopupMenuItem(value: 'delete', child: Text('Eliminar')),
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
