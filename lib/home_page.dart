import 'package:flutter/material.dart';

import 'services/database_service.dart';
import 'modules/credits/credits_page.dart';

class HomePage extends StatefulWidget {
  final void Function(int index, {CreditFilter? creditFilter}) onNavigate;

  const HomePage({super.key, required this.onNavigate});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;

  int _creditsActivos = 0;
  int _creditsEnMora = 0;
  int _cuotasVencidas = 0;
  int _cuotasHoy = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _loadDashboard() async {
    if (mounted) setState(() => _loading = true);

    final credits = await _db.getCredits();
    final activeOrMora = credits.where((c) => c.status != 'finalizado').toList();

    final activos = credits.where((c) => c.status == 'activo').length;
    final mora = credits.where((c) => c.status == 'mora').length;

    var vencidas = 0;
    var hoy = 0;

    final now = _dateOnly(DateTime.now());

    for (final c in activeOrMora) {
      if (c.id == null) continue;

      final inst = await _db.getInstallmentsByCredit(c.id!);

      for (final i in inst) {
        if (i.status == 'pagada') continue;
        final due = _dateOnly(DateTime.parse(i.dueDate));

        if (due.isAtSameMomentAs(now)) {
          hoy++;
        } else if (due.isBefore(now)) {
          vencidas++;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _creditsActivos = activos;
      _creditsEnMora = mora;
      _cuotasVencidas = vencidas;
      _cuotasHoy = hoy;
      _loading = false;
    });
  }

  void _openCredits(CreditFilter f) {
    widget.onNavigate(3, creditFilter: f);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 6),
          const Text(
            'Dashboard',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 12),

          // 2x2 grande, con color y clic
          Row(
            children: [
              Expanded(
                child: _bigMetricCard(
                  title: 'Créditos activos',
                  value: _creditsActivos.toString(),
                  icon: Icons.play_circle_outline,
                  accent: Colors.green,
                  onTap: () => _openCredits(CreditFilter.active),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _bigMetricCard(
                  title: 'En mora',
                  value: _creditsEnMora.toString(),
                  icon: Icons.warning_amber_rounded,
                  accent: Colors.red,
                  onTap: () => _openCredits(CreditFilter.mora),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _bigMetricCard(
                  title: 'Cuotas vencidas',
                  value: _cuotasVencidas.toString(),
                  icon: Icons.event_busy,
                  accent: Colors.orange,
                  onTap: () => _openCredits(CreditFilter.overdueInstallments),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _bigMetricCard(
                  title: 'Cobrar hoy',
                  value: _cuotasHoy.toString(),
                  icon: Icons.today,
                  accent: Colors.blue,
                  onTap: () => _openCredits(CreditFilter.dueToday),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Notas: “Cuotas vencidas” cuenta cuotas no pagadas con fecha anterior a hoy (no incluye cuotas futuras).',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _bigMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withOpacity(0.45)),
          color: accent.withOpacity(0.10),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: accent.withOpacity(0.18),
              ),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
