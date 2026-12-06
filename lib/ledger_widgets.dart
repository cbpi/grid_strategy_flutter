import 'package:flutter/material.dart';

import 'app_theme.dart';

class LedgerPalette {
  static const paper = Color(0xFFF6F1E6);
  static const paperLift = Color(0xFFFBF7EF);
  static const ink = Color(0xFF292720);
  static const ink2 = Color(0xFF514D44);
  static const muted = Color(0xFF797367);
  static const hair = Color(0xFFD8D0C2);
  static const hairSoft = Color(0xFFE7E0D4);
  static const red = Color(0xFFE23B22);
  static const green = Color(0xFF2E6A4B);

  static Color get canvas => appIsNight ? AppPalette.darkCanvas : paper;
  static Color get surface => appIsNight ? AppPalette.darkSurface : paperLift;
  static Color get foreground => appIsNight ? AppPalette.darkInk : ink;
  static Color get secondary => appIsNight ? AppPalette.darkMuted : muted;
  static Color get rule => appIsNight ? Colors.white24 : hair;
  static Color get redSignal => appIsNight ? const Color(0xFFFF765F) : red;
  static Color get greenSignal => appIsNight ? const Color(0xFF79AA8A) : green;
}

class LedgerPageFrame extends StatelessWidget {
  const LedgerPageFrame({
    super.key,
    required this.selectedRoute,
    required this.pageLabel,
    required this.pageNumber,
    required this.body,
    required this.footerNote,
    required this.drawer,
    this.trailingLabel = '',
    this.onTrailing,
    this.actions,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.footerContent,
  });

  final String selectedRoute;
  final String pageLabel;
  final String pageNumber;
  final String footerNote;
  final String trailingLabel;
  final VoidCallback? onTrailing;
  final Widget body;
  final Widget? actions;
  final Widget drawer;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Widget? footerContent;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: LedgerPalette.canvas,
    drawer: drawer,
    appBar: AppBar(
      toolbarHeight: 36,
      backgroundColor: LedgerPalette.canvas,
      foregroundColor: LedgerPalette.foreground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleSpacing: 0,
      leadingWidth: 76,
      leading: Builder(
        builder: (context) => TextButton.icon(
          key: const Key('menu'),
          onPressed: () => Scaffold.of(context).openDrawer(),
          style: TextButton.styleFrom(
            foregroundColor: LedgerPalette.foreground,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.menu, size: 15),
          label: const Text('目录', style: TextStyle(fontSize: 12)),
        ),
      ),
      title: Text(
        'Grid Strategy',
        style: TextStyle(
          color: LedgerPalette.ink2,
          fontFamily: 'serif',
          fontSize: 12,
          fontWeight: FontWeight.w400,
          letterSpacing: .2,
        ),
      ),
      actions: [
        if (actions != null)
          actions!
        else if (trailingLabel.isNotEmpty)
          TextButton(
            key: Key(
              selectedRoute == '/grid'
                  ? 'grid-refresh'
                  : selectedRoute == '/watch'
                  ? 'watch-top-time'
                  : 'scan-refresh',
            ),
            onPressed: onTrailing,
            style: TextButton.styleFrom(
              foregroundColor: LedgerPalette.foreground,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(trailingLabel, style: const TextStyle(fontSize: 12)),
          ),
      ],
    ),
    body: ColoredBox(
      color: LedgerPalette.canvas,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 0, 21, 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    pageLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: LedgerPalette.secondary,
                      fontSize: 11,
                    ),
                  ),
                ),
                Text(
                  pageNumber,
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: LedgerPalette.rule),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(21, 7, 21, 18),
                child: body,
              ),
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 7, 20, 5),
        decoration: BoxDecoration(
          color: LedgerPalette.canvas,
          border: Border(top: BorderSide(color: LedgerPalette.rule)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (footerContent != null)
              footerContent!
            else if (primaryLabel != null || secondaryLabel != null)
              Row(
                children: [
                  if (primaryLabel != null)
                    Expanded(
                      child: _LedgerActionButton(
                        key: Key(
                          selectedRoute == '/grid'
                              ? 'grid-update'
                              : selectedRoute == '/turnover'
                              ? 'scan-rescan'
                              : selectedRoute == '/watch'
                              ? 'watch-refresh'
                              : 'primary-action',
                        ),
                        label: primaryLabel!,
                        onPressed: onPrimary,
                        primary: true,
                      ),
                    ),
                  if (primaryLabel != null && secondaryLabel != null)
                    const SizedBox(width: 8),
                  if (secondaryLabel != null)
                    Expanded(
                      child: _LedgerActionButton(
                        key: Key(
                          selectedRoute == '/grid'
                              ? 'grid-records'
                              : selectedRoute == '/turnover'
                              ? 'scan-batch'
                              : selectedRoute == '/watch'
                              ? 'watch-go-scan'
                              : 'secondary-action',
                        ),
                        label: secondaryLabel!,
                        onPressed: onSecondary,
                        primary: false,
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 5),
            Row(
              children: [
                Expanded(
                  child: Text(
                    footerNote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: LedgerPalette.secondary,
                      fontSize: 10,
                    ),
                  ),
                ),
                Text(
                  pageNumber,
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _LedgerActionButton extends StatelessWidget {
  const _LedgerActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 38,
    child: primary
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: appIsNight
                  ? LedgerPalette.ink2
                  : LedgerPalette.ink,
              foregroundColor: LedgerPalette.paper,
              shape: const RoundedRectangleBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(fontSize: 12),
              elevation: 0,
            ),
            child: Text(label),
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: LedgerPalette.foreground,
              side: BorderSide(color: LedgerPalette.rule),
              shape: const RoundedRectangleBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(fontSize: 12),
            ),
            child: Text(label),
          ),
  );
}
