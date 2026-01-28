import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:credit_flowflutter/services/database_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final DatabaseService _db = DatabaseService();

  bool _loading = true;

  // Créditos
  int creditsActive = 0;
  int creditsMora = 0;
  int creditsFinal = 0;

  // Cuotas OPERATIVAS (no incluye futuras)
  int dueTodayCount = 0; // vence hoy (no pagada)
  double dueTodayAmount = 0;

  int overduePendingCount = 0; // vencida (antes de hoy), no pagada, sin mora marcada
  double overduePendingAmount = 0;

  int overdueMoraCount = 0; // en mora (no pagada)
  double overdueMoraAmount = 0;

  // Total por cobrar (solo vencidas/hoy, no futuras)
  double outstandingDueAmount = 0;

  String _fmtMoney(double v) => v.toStringAsFixed(2);

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _loading = true);

    try {
      final db = await _db.database;
      final todayIso = _dateOnly(DateTime.now()).toIso8601String();

      // ---- Créditos por estado ----
      creditsActive = Sqflite.firstIntValue(await db.rawQuery(
        "SELECT COUNT(*) FROM credits WHERE status = 'activo'",
      )) ??
          0;
      creditsMora = Sqflite.firstIntValue(await db.rawQuery(
        "SELECT COUNT(*) FROM credits WHERE status = 'mora'",
      )) ??
          0;
      creditsFinal = Sqflite.firstIntValue(await db.rawQuery(
        "SELECT COUNT(*) FROM credits WHERE status = 'finalizado'",
      )) ??
          0;

      // ---- Cuotas que vencen HOY (cobrables hoy) ----
      final dueTodayRes = await db.rawQuery('''
        SELECT 
          COUNT(*) AS cnt,
          COALESCE(SUM(amount + lateFee), 0) AS total
        FROM installments
        WHERE status != 'pagada'
          AND substr(dueDate, 1, 10) = substr(?, 1, 10)
      ''', [todayIso]);

      dueTodayCount = (dueTodayRes.first['cnt'] as int?) ?? 0;
      dueTodayAmount =
          (dueTodayRes.first['total'] as num?)?.toDouble() ?? 0.0;

      // ---- Vencidas (antes de hoy) SIN mora marcada ----
      // Estas son las "pendientes" operativas que tú mencionas (ya vencieron).
      final overduePendingRes = await db.rawQuery('''
        SELECT 
          COUNT(*) AS cnt,
          COALESCE(SUM(amount + lateFee), 0) AS total
        FROM installments
        WHERE status = 'pendiente'
          AND substr(dueDate, 1, 10) < substr(?, 1, 10)
      ''', [todayIso]);

      overduePendingCount = (overduePendingRes.first['cnt'] as int?) ?? 0;
      overduePendingAmount =
          (overduePendingRes.first['total'] as num?)?.toDouble() ?? 0.0;

      // ---- En mora (no pagadas) ----
      final overdueMoraRes = await db.rawQuery('''
        SELECT 
          COUNT(*) AS cnt,
          COALESCE(SUM(amount + lateFee), 0) AS total
        FROM installments
        WHERE status = 'mora'
      ''');

      overdueMoraCount = (overdueMoraRes.first['cnt'] as int?) ?? 0;
      overdueMoraAmount =
          (overdueMoraRes.first['total'] as num?)?.toDouble() ?? 0.0;

      // ---- Total por cobrar vencido/hoy (NO incluye cuotas futuras) ----
      final outstandingDueRes = await db.rawQuery('''
        SELECT COALESCE(SUM(amount + lateFee), 0) AS total
        FROM installments
        WHERE status != 'pagada'
          AND substr(dueDate, 1, 10) <= substr(?, 1, 10)
      ''', [todayIso]);

      outstandingDueAmount =
          (outstandingDueRes.first['total'] as num?)?.toDouble() ?? 0.0;

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error cargando dashboard: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadStats,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Dashboard',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            _moneyHero(),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _statCard(
                    title: 'Cobrar hoy',
                    value: '$dueTodayCount',
                    subtitle: '\$${_fmtMoney(dueTodayAmount)}',
                    icon: Icons.today,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _statCard(
                    title: 'Vencidas',
                    value: '$overduePendingCount',
                    subtitle: '\$${_fmtMoney(overduePendingAmount)}',
                    icon: Icons.schedule,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            _sectionTitle('Mora'),
            const SizedBox(height: 8),
            _wideCard(
              icon: Icons.warning_amber,
              title: 'Cuotas en mora',
              value: '$overdueMoraCount',
              subtitle: '\$${_fmtMoney(overdueMoraAmount)}',
            ),

            const SizedBox(height: 12),

            _sectionTitle('Créditos'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _pillCard(
                    label: 'Activos',
                    value: creditsActive,
                    color: Colors.orange,
                    icon: Icons.play_circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _pillCard(
                    label: 'En mora',
                    value: creditsMora,
                    color: Colors.red,
                    icon: Icons.report,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _pillCard(
                    label: 'Finalizados',
                    value: creditsFinal,
                    color: Colors.green,
                    icon: Icons.check_circle,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) {
    return Text(
      t,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    );
  }

  Widget _moneyHero() {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.account_balance_wallet, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total por cobrar (vencido + hoy)'),
                  const SizedBox(height: 4),
                  Text(
                    '\$${_fmtMoney(outstandingDueAmount)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                ],
              ),
            ),
            IconButton(
              tooltip: 'Refrescar',
              onPressed: _loadStats,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
  }) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 8),
                Expanded(child: Text(title)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(subtitle),
          ],
        ),
      ),
    );
  }

  Widget _wideCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
  }) {
    return Card(
      elevation: 0,
      child: ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
    );
  }

  Widget _pillCard({
    required String label,
    required int value,
    required Color color,
    required IconData icon,
  }) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 8),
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
