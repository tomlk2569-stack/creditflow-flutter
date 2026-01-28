import 'package:flutter/material.dart';

import 'services/theme_service.dart';

import 'home_page.dart';
import 'modules/clients/clients_page.dart';
import 'modules/products/products_page.dart';
import 'modules/credits/credits_page.dart';
import 'modules/vendors/vendors_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  CreditFilter _creditsFilter = CreditFilter.all;

  void _navigateTo(int index, {CreditFilter? creditFilter}) {
    setState(() {
      _index = index;
      if (creditFilter != null) _creditsFilter = creditFilter;
    });
  }

  String get _title {
    switch (_index) {
      case 0:
        return 'CreditFlow';
      case 1:
        return 'Clientes';
      case 2:
        return 'Productos';
      case 3:
        return 'Créditos';
      case 4:
        return 'Vendedores';
      default:
        return 'CreditFlow';
    }
  }

  @override
  Widget build(BuildContext context) {
    // NOTA: no const porque HomePage recibe callback y CreditsPage recibe filtro
    final tabs = <Widget>[
      HomePage(onNavigate: _navigateTo),
      const ClientsPage(),
      const ProductsPage(),
      CreditsPage(initialFilter: _creditsFilter),
      const VendorsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeService.instance.mode,
            builder: (context, mode, _) {
              final isDark = mode == ThemeMode.dark;
              return IconButton(
                tooltip: isDark ? 'Modo claro' : 'Modo oscuro',
                icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                onPressed: () => ThemeService.instance.toggle(),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Clientes',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Productos',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Créditos',
          ),
          NavigationDestination(
            icon: Icon(Icons.badge_outlined),
            selectedIcon: Icon(Icons.badge),
            label: 'Vendedores',
          ),
        ],
      ),
    );
  }
}
