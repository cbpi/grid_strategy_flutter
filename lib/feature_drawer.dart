import 'package:flutter/material.dart';

import 'ledger_widgets.dart';
import 'signing_expiry_indicator.dart';

class AppFeatureDrawer extends StatelessWidget {
  const AppFeatureDrawer({super.key, required this.selectedRoute});

  final String selectedRoute;

  static const _mainItems = [
    _FeatureItem('/grid', '网格策略', '002402 和而泰 / 12', 'drawer-entry-grid'),
    _FeatureItem('/turnover', '换手率选股', '筛选单 / 28', 'drawer-entry-scan'),
    _FeatureItem('/averaging', '补仓计算', '稿纸 / 41', 'drawer-entry-calc'),
  ];

  void _navigate(BuildContext context, String route) {
    Navigator.of(context).pop();
    if (route == selectedRoute) return;
    Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
  }

  @override
  Widget build(BuildContext context) => Drawer(
    key: const Key('drawer'),
    width: 300,
    backgroundColor: LedgerPalette.surface,
    shape: const RoundedRectangleBorder(),
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 23, 18, 19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Grid Strategy',
                  style: TextStyle(
                    color: LedgerPalette.foreground,
                    fontFamily: 'serif',
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '本机 · 本地',
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  '目录',
                  style: TextStyle(
                    color: LedgerPalette.foreground,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: LedgerPalette.rule),
          for (final item in _mainItems)
            _DrawerEntry(
              item: item,
              selected: selectedRoute == item.route,
              onTap: () => _navigate(context, item.route),
            ),
          Divider(height: 1, color: LedgerPalette.rule),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 20, 4),
            child: Text(
              '在册',
              style: TextStyle(color: LedgerPalette.secondary, fontSize: 12),
            ),
          ),
          _DrawerEntry(
            item: const _FeatureItem(
              '/watch',
              '次日观察',
              '复核单 / 33',
              'drawer-entry-watch',
            ),
            selected: selectedRoute == '/watch',
            onTap: () => _navigate(context, '/watch'),
          ),
          const Spacer(),
          Divider(height: 1, color: LedgerPalette.rule),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 15, 20, 8),
            child: Text(
              '本地数据 · 无账户 · 不交易',
              style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 14, 4),
            child: SigningExpiryIndicator(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 20, 19),
            child: Text(
              'Grid Strategy 1.0.0+1',
              style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DrawerEntry extends StatelessWidget {
  const _DrawerEntry({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _FeatureItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    key: Key(item.qa),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      child: Row(
        children: [
          Container(
            width: selected ? 10 : 4,
            height: 2,
            color: selected ? LedgerPalette.foreground : LedgerPalette.rule,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: TextStyle(
                    color: LedgerPalette.foreground,
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.detail,
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _FeatureItem {
  const _FeatureItem(this.route, this.label, this.detail, this.qa);

  final String route;
  final String label;
  final String detail;
  final String qa;
}
