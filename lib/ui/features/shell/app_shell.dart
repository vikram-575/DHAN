import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/loading_view.dart';
import '../app_controller.dart';
import '../dashboard/dashboard_view.dart';
import '../labour/labour_view.dart';
import '../parties/parties_view.dart';
import '../records/records_view.dart';
import '../reports/reports_view.dart';
import '../settings/settings_view.dart';
import '../stock/stock_view.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});
  final AppController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  static const _titles = [
    'Dhan Manager',
    'Buying & Loading',
    'Godown Stock',
    'Parties & Khata',
    'Labour & Wages',
    'Daily Averages',
  ];

  static const _destinations = [
    (Icons.dashboard_outlined, Icons.dashboard_rounded, 'Home'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Records'),
    (Icons.inventory_2_outlined, Icons.inventory_2_rounded, 'Stock'),
    (Icons.people_outline, Icons.people_rounded, 'Parties'),
    (Icons.engineering_outlined, Icons.engineering_rounded, 'Labour'),
    (Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'Reports'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        if (c.isLoading) return const LoadingView();
        final pages = [
          DashboardView(
            controller: c,
            onNavigateTab: (idx) => setState(() => _selectedIndex = idx),
          ),
          RecordsView(controller: c),
          StockView(controller: c),
          PartiesView(controller: c),
          LabourView(controller: c),
          ReportsView(controller: c),
        ];

        final body = c.error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.negative, size: 42),
                          const SizedBox(height: 10),
                          Text('Database error: ${c.error}', textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: c.refresh, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  )
                : IndexedStack(index: _selectedIndex, children: pages);

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;

            return Scaffold(
              appBar: AppBar(
                title: Row(
                  children: [
                    if (_selectedIndex == 0) ...[
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.grass_rounded, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(
                        _titles[_selectedIndex],
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: 'Settings & Backup',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsView(controller: c),
                      ),
                    ),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              ),
              body: isWide
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
                          labelType: NavigationRailLabelType.all,
                          backgroundColor: AppColors.surface,
                          indicatorColor: AppColors.primaryLight,
                          destinations: [
                            for (final d in _destinations)
                              NavigationRailDestination(
                                icon: Icon(d.$1),
                                selectedIcon: Icon(d.$2, color: AppColors.primary),
                                label: Text(d.$3),
                              ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: body),
                      ],
                    )
                  : body,
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () => showQuickAddSheet(context, c),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Entry', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              bottomNavigationBar: isWide
                  ? null
                  : Container(
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: AppColors.border)),
                      ),
                      child: NavigationBar(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
                        destinations: [
                          for (final d in _destinations)
                            NavigationDestination(
                              icon: Icon(d.$1),
                              selectedIcon: Icon(d.$2),
                              label: d.$3,
                            ),
                        ],
                      ),
                    ),
            );
          },
        );
      },
    );
  }
}
