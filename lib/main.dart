import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';
import 'averaging_calculator_page.dart';
import 'feature_drawer.dart';
import 'ledger_widgets.dart';
import 'turnover_screener_page.dart';

Color get _ink => appIsNight ? AppPalette.darkInk : AppPalette.lightInk;
Color get _muted => appIsNight ? AppPalette.darkMuted : AppPalette.lightMuted;
Color get _canvas =>
    appIsNight ? AppPalette.darkCanvas : AppPalette.lightCanvas;
const _green = Color(0xFF2E6A4B);
const _red = Color(0xFFE23B22);
const _amber = Color(0xFFE23B22);
const _storageKey = 'grid_strategy_flutter_v1';
const _gridShares = 500;
const _lotSize = 100;
const _closeSeriesDec04 = [
  16.35,
  16.69,
  16.87,
  16.41,
  16.25,
  15.66,
  15.81,
  15.55,
  15.02,
  14.06,
  14.55,
  15.04,
  14.26,
  14.12,
  15.12,
  15.73,
  15.23,
  15.67,
  15.56,
  14.99,
];

void main() {
  runApp(const GridStrategyApp());
}

class GridStrategyApp extends StatefulWidget {
  const GridStrategyApp({super.key});

  @override
  State<GridStrategyApp> createState() => _GridStrategyAppState();
}

class _GridStrategyAppState extends State<GridStrategyApp>
    with WidgetsBindingObserver {
  Timer? _themeTimer;

  DateTime get _beijingNow =>
      DateTime.now().toUtc().add(const Duration(hours: 8));

  bool _isNightAt(DateTime beijingTime) =>
      beijingTime.hour >= 19 || beijingTime.hour < 7;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appIsNight = _isNightAt(_beijingNow);
    _scheduleThemeSwitch();
  }

  void _scheduleThemeSwitch() {
    _themeTimer?.cancel();
    final now = _beijingNow;
    final nextHour = now.hour < 7 ? 7 : (now.hour < 19 ? 19 : 31);
    final boundary = DateTime.utc(now.year, now.month, now.day, nextHour);
    _themeTimer = Timer(boundary.difference(now), () {
      if (!mounted) return;
      final shouldBeNight = _isNightAt(_beijingNow);
      if (appIsNight != shouldBeNight) {
        setState(() => appIsNight = shouldBeNight);
      }
      _scheduleThemeSwitch();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final shouldBeNight = _isNightAt(_beijingNow);
      if (appIsNight != shouldBeNight) {
        setState(() => appIsNight = shouldBeNight);
      }
      _scheduleThemeSwitch();
    }
  }

  @override
  void dispose() {
    _themeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Grid Strategy',
      debugShowCheckedModeBanner: false,
      theme: AppPalette.theme(Brightness.light),
      darkTheme: AppPalette.theme(Brightness.dark),
      themeMode: appIsNight ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => ColoredBox(
        color: appIsNight ? AppPalette.darkCanvas : AppPalette.lightCanvas,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 393),
            child: child!,
          ),
        ),
      ),
      home: const GridStrategyPage(),
      routes: {
        '/grid': (_) => const GridStrategyPage(),
        '/turnover': (_) => const TurnoverScreenerPage(),
        '/watch': (_) => const TurnoverScreenerPage(initialWatch: true),
        '/averaging': (_) => const AveragingCalculatorPage(),
      },
    );
  }
}

class TradeLog {
  TradeLog({
    required this.time,
    required this.action,
    required this.price,
    required this.shares,
    required this.profit,
  });

  final String time;
  final String action;
  final double price;
  final int shares;
  final double profit;

  Map<String, dynamic> toJson() => {
    'time': time,
    'action': action,
    'price': price,
    'shares': shares,
    'profit': profit,
  };

  factory TradeLog.fromJson(Map<String, dynamic> json) => TradeLog(
    time: json['time'] as String? ?? '',
    action: json['action'] as String? ?? '',
    price: _number(json['price']),
    shares: _number(json['shares']).round(),
    profit: _number(json['profit']),
  );
}

class StrategyLog {
  StrategyLog({required this.time, required this.action, required this.detail});

  final String time;
  final String action;
  final String detail;

  Map<String, dynamic> toJson() => {
    'time': time,
    'action': action,
    'detail': detail,
  };

  factory StrategyLog.fromJson(Map<String, dynamic> json) => StrategyLog(
    time: json['time'] as String? ?? '',
    action: json['action'] as String? ?? '',
    detail: json['detail'] as String? ?? '',
  );
}

class SnapshotRecord {
  SnapshotRecord({
    required this.id,
    required this.dataDate,
    required this.price,
    required this.ma20,
    required this.holdings,
    required this.costPrice,
    required this.basePrice,
    required this.createdAt,
  });

  final String id;
  final String dataDate;
  final double price;
  final double ma20;
  final int holdings;
  final double costPrice;
  final double basePrice;
  final String createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'dataDate': dataDate,
    'price': price,
    'ma20': ma20,
    'holdings': holdings,
    'costPrice': costPrice,
    'basePrice': basePrice,
    'createdAt': createdAt,
  };

  factory SnapshotRecord.fromJson(Map<String, dynamic> json) => SnapshotRecord(
    id: json['id'] as String? ?? '',
    dataDate: json['dataDate'] as String? ?? '',
    price: _number(json['price']),
    ma20: _number(json['ma20']),
    holdings: _number(json['holdings']).round(),
    costPrice: _number(json['costPrice']),
    basePrice: _number(json['basePrice']),
    createdAt: json['createdAt'] as String? ?? '',
  );
}

class StockProfile {
  StockProfile({
    required this.symbol,
    required this.name,
    this.dataDate = '',
    this.price,
    this.changePercent,
    this.previousClose,
    this.openPrice,
    this.highPrice,
    this.lowPrice,
    this.ma20,
    this.basePrice,
    this.holdings = 0,
    this.costPrice = 0,
    this.realizedPnl = 0,
    this.lastUpdatedAt = '',
    List<TradeLog>? tradeLogs,
    List<StrategyLog>? strategyLogs,
    List<SnapshotRecord>? snapshots,
  }) : tradeLogs = tradeLogs ?? [],
       strategyLogs = strategyLogs ?? [],
       snapshots = snapshots ?? [];

  final String symbol;
  String name;
  String dataDate;
  double? price;
  double? changePercent;
  double? previousClose;
  double? openPrice;
  double? highPrice;
  double? lowPrice;
  double? ma20;
  double? basePrice;
  int holdings;
  double costPrice;
  double realizedPnl;
  String lastUpdatedAt;
  List<TradeLog> tradeLogs;
  List<StrategyLog> strategyLogs;
  List<SnapshotRecord> snapshots;

  double get totalCost => holdings * costPrice;

  Map<String, dynamic> toJson() => {
    'symbol': symbol,
    'name': name,
    'dataDate': dataDate,
    'price': price,
    'changePercent': changePercent,
    'previousClose': previousClose,
    'openPrice': openPrice,
    'highPrice': highPrice,
    'lowPrice': lowPrice,
    'ma20': ma20,
    'basePrice': basePrice,
    'holdings': holdings,
    'costPrice': costPrice,
    'realizedPnl': realizedPnl,
    'lastUpdatedAt': lastUpdatedAt,
    'tradeLogs': tradeLogs.map((item) => item.toJson()).toList(),
    'strategyLogs': strategyLogs.map((item) => item.toJson()).toList(),
    'snapshots': snapshots.map((item) => item.toJson()).toList(),
  };

  factory StockProfile.fromJson(Map<String, dynamic> json) => StockProfile(
    symbol: json['symbol'] as String? ?? '',
    name: json['name'] as String? ?? '',
    dataDate: json['dataDate'] as String? ?? '',
    price: _nullableNumber(json['price']),
    changePercent: _nullableNumber(json['changePercent']),
    previousClose: _nullableNumber(json['previousClose']),
    openPrice: _nullableNumber(json['openPrice']),
    highPrice: _nullableNumber(json['highPrice']),
    lowPrice: _nullableNumber(json['lowPrice']),
    ma20: _nullableNumber(json['ma20']),
    basePrice: _nullableNumber(json['basePrice']),
    holdings: _number(json['holdings']).round(),
    costPrice: _number(json['costPrice']),
    realizedPnl: _number(json['realizedPnl']),
    lastUpdatedAt: json['lastUpdatedAt'] as String? ?? '',
    tradeLogs: _listOf(json['tradeLogs'], (item) => TradeLog.fromJson(item)),
    strategyLogs: _listOf(
      json['strategyLogs'],
      (item) => StrategyLog.fromJson(item),
    ),
    snapshots: _listOf(
      json['snapshots'],
      (item) => SnapshotRecord.fromJson(item),
    ),
  );
}

double _number(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? 0;
}

double? _nullableNumber(dynamic value) {
  if (value == null) return null;
  final result = _number(value);
  return result == 0 && '$value' != '0' ? null : result;
}

List<T> _listOf<T>(dynamic value, T Function(Map<String, dynamic>) mapper) {
  if (value is! List) return [];
  return value.whereType<Map<String, dynamic>>().map(mapper).toList();
}

class MarketData {
  const MarketData({
    required this.price,
    required this.ma20,
    required this.date,
    required this.name,
    this.changePercent,
    this.previousClose,
    this.openPrice,
    this.highPrice,
    this.lowPrice,
  });

  final double price;
  final double ma20;
  final String date;
  final String name;
  final double? changePercent;
  final double? previousClose;
  final double? openPrice;
  final double? highPrice;
  final double? lowPrice;
}

class GridLevel {
  const GridLevel(this.label, this.price, this.isSell);

  final String label;
  final double? price;
  final bool isSell;
}

class _GridPriceRuler extends StatelessWidget {
  const _GridPriceRuler({
    required this.base,
    required this.price,
    required this.ma20,
    required this.levels,
    required this.foreground,
    required this.muted,
    required this.buy,
    required this.sell,
    required this.accent,
  });

  final double? base;
  final double? price;
  final double? ma20;
  final List<GridLevel> levels;
  final Color foreground;
  final Color muted;
  final Color buy;
  final Color sell;
  final Color accent;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GridPriceRulerPainter(
      base: base,
      price: price,
      ma20: ma20,
      levels: levels,
      foreground: foreground,
      muted: muted,
      buy: buy,
      sell: sell,
      accent: accent,
    ),
    child: const SizedBox.expand(),
  );
}

class _MiniClosePainter extends CustomPainter {
  const _MiniClosePainter(
    this.values,
    this.ma20,
    this.ink,
    this.muted,
    this.accent,
  );
  final List<double> values;
  final double ma20;
  final Color ink;
  final Color muted;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minValue = values.reduce(min);
    final maxValue = values.reduce(max);
    final range = (maxValue - minValue).abs() < .001
        ? 1.0
        : maxValue - minValue;
    Offset point(int index, double value) => Offset(
      index / (values.length - 1) * (size.width - 3) + 1.5,
      size.height - 2 - (value - minValue) / range * (size.height - 5),
    );
    final line = Path()
      ..moveTo(point(0, values.first).dx, point(0, values.first).dy);
    for (var index = 1; index < values.length; index++) {
      line.lineTo(
        point(index, values[index]).dx,
        point(index, values[index]).dy,
      );
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = ink.withValues(alpha: .72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    if (ma20 >= minValue && ma20 <= maxValue) {
      final y = point(0, ma20).dy;
      final dash = Paint()
        ..color = muted.withValues(alpha: .45)
        ..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 6) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + 3).clamp(0, size.width).toDouble(), y),
          dash,
        );
      }
    }
    final last = point(values.length - 1, values.last);
    canvas.drawCircle(last, 2.2, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _MiniClosePainter oldDelegate) =>
      values != oldDelegate.values ||
      ma20 != oldDelegate.ma20 ||
      ink != oldDelegate.ink;
}

class _GridPriceRulerPainter extends CustomPainter {
  const _GridPriceRulerPainter({
    required this.base,
    required this.price,
    required this.ma20,
    required this.levels,
    required this.foreground,
    required this.muted,
    required this.buy,
    required this.sell,
    required this.accent,
  });

  final double? base;
  final double? price;
  final double? ma20;
  final List<GridLevel> levels;
  final Color foreground;
  final Color muted;
  final Color buy;
  final Color sell;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 20.0;
    final bottom = size.height - 36;
    final span = bottom - top;
    final axis = size.width * .47;
    double yAt(double pct) => top + (6 - pct) / 12 * span;
    void label(
      String text,
      Offset offset, {
      required Color color,
      double fontSize = 11,
      bool mono = false,
      double? maxWidth,
      TextAlign align = TextAlign.left,
    }) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontFamily: mono ? 'monospace' : null,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: align,
        maxLines: 1,
      )..layout(maxWidth: maxWidth ?? size.width);
      painter.paint(canvas, offset);
    }

    final sellFill = Paint()..color = sell.withValues(alpha: .07);
    final buyFill = Paint()..color = buy.withValues(alpha: .11);
    canvas.drawRect(Rect.fromLTRB(0, yAt(6), size.width, yAt(2)), sellFill);
    canvas.drawRect(Rect.fromLTRB(0, yAt(-2), size.width, yAt(-6)), buyFill);
    final fine = Paint()
      ..color = muted.withValues(alpha: .24)
      ..strokeWidth = 1;
    for (var pct = -5.5; pct <= 5.5; pct += .5) {
      if (pct % 2 == 0) continue;
      canvas.drawLine(
        Offset(axis - 20, yAt(pct)),
        Offset(axis + 2, yAt(pct)),
        fine,
      );
    }
    canvas.drawLine(
      Offset(axis, top),
      Offset(axis, bottom),
      Paint()
        ..color = muted.withValues(alpha: .46)
        ..strokeWidth = 1,
    );
    if (base != null && base! > 0) {
      final currentPct = price == null ? null : ((price! / base!) - 1) * 100;
      final currentY = currentPct == null
          ? null
          : yAt(currentPct.clamp(-6.0, 6.0).toDouble());
      for (final level in levels) {
        if (level.price == null) continue;
        final pct = ((level.price! / base!) - 1) * 100;
        final y = yAt(pct);
        final isBase = pct.abs() < .01;
        final triggered =
            price != null &&
            (level.isSell ? price! >= level.price! : price! <= level.price!);
        final color = isBase
            ? foreground
            : level.isSell
            ? sell
            : buy.withValues(alpha: triggered ? 1 : .72);
        canvas.drawLine(
          Offset(axis - 21, y),
          Offset(axis, y),
          Paint()
            ..color = color.withValues(alpha: .9)
            ..strokeWidth = isBase ? 2 : 1,
        );
        label(
          level.isSell
              ? '卖出'
              : triggered
              ? '已触发'
              : '未触发',
          Offset(0, y - 7),
          color: triggered ? foreground : muted,
          fontSize: 10,
          maxWidth: axis - 26,
        );
        label(
          _money(level.price!),
          Offset(axis + 7, y - 8),
          color: foreground,
          fontSize: 13,
          mono: true,
          maxWidth: size.width - axis - 44,
        );
        label(
          '${pct > 0 ? '+' : ''}${pct.toStringAsFixed(0)}%',
          Offset(size.width - 34, y - 7),
          color: muted,
          fontSize: 10,
          mono: true,
          maxWidth: 34,
          align: TextAlign.right,
        );
      }
      final baseY = yAt(0);
      canvas.drawLine(
        Offset(axis - 21, baseY),
        Offset(axis, baseY),
        Paint()
          ..color = foreground.withValues(alpha: .9)
          ..strokeWidth = 2,
      );
      final currentAtBase = currentPct != null && currentPct.abs() < .15;
      if (!currentAtBase) {
        label(
          '基准',
          Offset(0, baseY - 7),
          color: foreground,
          fontSize: 10,
          maxWidth: axis - 26,
        );
      }
      label(
        _money(base!),
        Offset(axis + 7, baseY - 8),
        color: foreground,
        fontSize: 13,
        mono: true,
        maxWidth: size.width - axis - 44,
      );
      label(
        '0%',
        Offset(size.width - 34, baseY - 7),
        color: muted,
        fontSize: 10,
        mono: true,
        maxWidth: 34,
        align: TextAlign.right,
      );
      if (ma20 != null) {
        final pct = ((ma20! / base!) - 1) * 100;
        final y = yAt(pct);
        final dash = Paint()
          ..color = muted.withValues(alpha: .62)
          ..strokeWidth = 1;
        for (double x = 0; x < size.width; x += 8) {
          canvas.drawLine(
            Offset(x, y),
            Offset((x + 4).clamp(0, size.width).toDouble(), y),
            dash,
          );
        }
        final nearestGrid = (pct / 2).round() * 2;
        final labelOffset = (pct - nearestGrid).abs() < .45
            ? (nearestGrid <= 0 ? 16.0 : -20.0)
            : 3.0;
        label(
          'MA20 ${_money(ma20!)}',
          Offset(axis + 7, y + labelOffset),
          color: muted,
          fontSize: 10,
          mono: true,
          maxWidth: size.width - axis - 8,
        );
      }
      if (price != null) {
        final pct = currentPct!;
        final y = currentY!;
        canvas.drawLine(
          Offset(0, y),
          Offset(axis + 1, y),
          Paint()
            ..color = accent
            ..strokeWidth = 2,
        );
        final notch = Path()
          ..moveTo(axis - 7, y - 5)
          ..lineTo(axis, y)
          ..lineTo(axis - 7, y + 5)
          ..close();
        canvas.drawPath(notch, Paint()..color = accent);
        final current = '现价 ${_money(price!)} 元';
        final nearestGrid = (pct / 2).round() * 2;
        final labelY = currentAtBase || (pct - nearestGrid).abs() < .45
            ? y - 25
            : y - 19;
        label(
          current,
          Offset(0, labelY.clamp(0, size.height - 18).toDouble()),
          color: accent,
          fontSize: 11,
          mono: true,
          maxWidth: axis - 10,
        );
      }
    } else {
      canvas.drawLine(Offset(axis, top), Offset(axis, bottom), fine);
      label(
        '尚未建立网格基准',
        Offset(0, size.height * .28),
        color: foreground,
        fontSize: 14,
      );
      label(
        '更新策略后生成六档',
        Offset(0, size.height * .28 + 24),
        color: muted,
        fontSize: 11,
      );
    }
    label('价格 / 元', Offset(0, size.height - 14), color: muted, fontSize: 10);
    label(
      '每档 500 股',
      Offset(size.width - 72, size.height - 14),
      color: muted,
      fontSize: 10,
      mono: true,
      maxWidth: 72,
      align: TextAlign.right,
    );
  }

  @override
  bool shouldRepaint(covariant _GridPriceRulerPainter oldDelegate) =>
      base != oldDelegate.base ||
      price != oldDelegate.price ||
      ma20 != oldDelegate.ma20 ||
      levels != oldDelegate.levels ||
      foreground != oldDelegate.foreground;
}

class GridStrategyPage extends StatefulWidget {
  const GridStrategyPage({
    super.key,
    this.autoRefresh = true,
    this.loadStorage = true,
  });

  final bool autoRefresh;
  final bool loadStorage;

  @override
  State<GridStrategyPage> createState() => _GridStrategyPageState();
}

class _GridStrategyPageState extends State<GridStrategyPage> {
  final _newStockController = TextEditingController();
  final _holdingsController = TextEditingController();
  final _costController = TextEditingController();
  final _bulkController = TextEditingController();
  final _tradePriceController = TextEditingController();
  final _tradeSharesController = TextEditingController();
  final _httpClient = http.Client();

  final Map<String, StockProfile> _profiles = {};
  String _selectedSymbol = '002402';
  bool _loading = false;
  bool _ready = false;
  String _marketError = '';
  String _tradeAction = '买入';
  int _recordsTab = 0;

  StockProfile get _profile => _profiles[_selectedSymbol]!;

  @override
  void initState() {
    super.initState();
    _hydrate();
  }

  @override
  void dispose() {
    _newStockController.dispose();
    _holdingsController.dispose();
    _costController.dispose();
    _bulkController.dispose();
    _tradePriceController.dispose();
    _tradeSharesController.dispose();
    _httpClient.close();
    super.dispose();
  }

  Future<void> _hydrate() async {
    final defaults = [
      StockProfile(
        symbol: '002402',
        name: '和而泰',
        dataDate: '2026-12-04',
        price: 14.99,
        changePercent: -3.66,
        previousClose: 15.56,
        openPrice: 15.65,
        highPrice: 15.93,
        lowPrice: 14.93,
        ma20: 15.45,
        basePrice: 15.80,
        holdings: 2200,
        costPrice: 16.38,
        realizedPnl: 410,
        lastUpdatedAt: '2026-12-04 20:17',
        tradeLogs: [
          TradeLog(
            time: '11-28 14:52',
            action: '买入',
            price: 15.80,
            shares: 500,
            profit: 0,
          ),
          TradeLog(
            time: '11-20 10:18',
            action: '卖出',
            price: 17.20,
            shares: 500,
            profit: 410,
          ),
          TradeLog(
            time: '11-12 14:03',
            action: '买入',
            price: 16.05,
            shares: 1000,
            profit: 0,
          ),
        ],
        snapshots: [
          SnapshotRecord(
            id: 'demo-1128',
            dataDate: '11-28 15:08',
            price: 15.82,
            ma20: 15.60,
            holdings: 2200,
            costPrice: 16.38,
            basePrice: 15.80,
            createdAt: '11-28 15:08',
          ),
          SnapshotRecord(
            id: 'demo-1127',
            dataDate: '11-27 15:06',
            price: 16.10,
            ma20: 15.72,
            holdings: 2200,
            costPrice: 16.38,
            basePrice: 16.10,
            createdAt: '11-27 15:06',
          ),
          SnapshotRecord(
            id: 'demo-1126',
            dataDate: '11-26 14:58',
            price: 16.05,
            ma20: 15.80,
            holdings: 2200,
            costPrice: 16.38,
            basePrice: 16.05,
            createdAt: '11-26 14:58',
          ),
        ],
        strategyLogs: [
          StrategyLog(time: '11-28 14:52', action: '更新策略', detail: '基准 15.80'),
          StrategyLog(time: '11-27 15:10', action: '载入快照', detail: '11-27'),
          StrategyLog(time: '11-26 10:35', action: '重置账户', detail: ''),
        ],
      ),
      StockProfile(
        symbol: '600326',
        name: '西藏天路',
        dataDate: '2026-12-04',
        price: 5.00,
        changePercent: -4.58,
        openPrice: 5.24,
        highPrice: 5.26,
        lowPrice: 4.98,
        ma20: 5.35,
      ),
      StockProfile(
        symbol: '002639',
        name: '雪人集团',
        dataDate: '2026-12-04',
        price: 12.05,
        changePercent: -8.02,
        openPrice: 12.75,
        highPrice: 12.93,
        lowPrice: 11.97,
        ma20: 13.54,
      ),
    ];
    for (final profile in defaults) {
      _profiles[profile.symbol] = profile;
    }

    if (widget.loadStorage) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_storageKey);
        if (raw != null) {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          final savedProfiles = data['profiles'];
          if (savedProfiles is Map) {
            for (final entry in savedProfiles.entries) {
              if (entry.value is Map<String, dynamic>) {
                _profiles[entry.key as String] = StockProfile.fromJson(
                  entry.value as Map<String, dynamic>,
                );
              }
            }
          }
          _selectedSymbol =
              data['selectedSymbol'] as String? ?? _selectedSymbol;
        }
      } catch (_) {
        // Keep the safe defaults when local data is malformed.
      }
    }

    if (!_profiles.containsKey(_selectedSymbol)) {
      _selectedSymbol = _profiles.keys.first;
    }
    final oldStarter = _profiles['002402'];
    final starterNeedsDesignSeed =
        oldStarter != null &&
        oldStarter.price == 21.33 &&
        oldStarter.ma20 == 21.35 &&
        oldStarter.basePrice == 21.33 &&
        oldStarter.holdings == 2200 &&
        oldStarter.costPrice == 22 &&
        oldStarter.realizedPnl == 0 &&
        oldStarter.tradeLogs.isEmpty &&
        oldStarter.strategyLogs.isEmpty &&
        oldStarter.snapshots.isEmpty;
    if (starterNeedsDesignSeed) {
      _profiles['002402'] = defaults.first;
      await _persist();
    }
    _syncInputControllers();
    if (mounted) setState(() => _ready = true);
    if (widget.autoRefresh) {
      await _refreshMarketData();
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode({
        'selectedSymbol': _selectedSymbol,
        'profiles': _profiles.map(
          (key, value) => MapEntry(key, value.toJson()),
        ),
      }),
    );
  }

  void _syncInputControllers() {
    _holdingsController.text = '${_profile.holdings}';
    _costController.text = _profile.costPrice == 0
        ? ''
        : _profile.costPrice.toStringAsFixed(2);
  }

  Future<MarketData> _fetchMarketData(String symbol) async {
    final prefix = symbol.startsWith(RegExp(r'[569]')) ? 'sh' : 'sz';
    final quoteUri = Uri.parse(
      'https://push2.eastmoney.com/api/qt/stock/get'
      '?secid=${prefix == 'sh' ? '1' : '0'}.$symbol'
      '&fields=f43,f44,f45,f46,f57,f58,f60,f170'
      '&ut=fa5fd1943c7b386f172d6893dbfba10b'
      '&fltt=2&invt=2',
    );
    final klineUri = Uri.parse(
      'https://push2his.eastmoney.com/api/qt/stock/kline/get'
      '?secid=${prefix == 'sh' ? '1' : '0'}.$symbol'
      '&ut=fa5fd1943c7b386f172d6893dbfba10b'
      '&fields1=f1,f2,f3,f4,f5,f6'
      '&fields2=f51,f52,f53,f54,f55,f56,f57,f58,f59,f60,f61'
      '&klt=101&fqt=1&beg=0&end=20500101',
    );

    final responses = await Future.wait([
      _getMarketResponse(quoteUri),
      _getMarketResponse(klineUri),
    ]);

    final quoteResponse = responses[0];
    final klineResponse = responses[1];
    if (quoteResponse.statusCode != 200 || klineResponse.statusCode != 200) {
      throw Exception('行情接口响应异常');
    }

    final quoteJson = jsonDecode(
      utf8.decode(quoteResponse.bodyBytes),
    ) as Map<String, dynamic>;
    final quoteData = quoteJson['data'] as Map<String, dynamic>?;
    if (quoteData == null) throw Exception('未获取到最新行情');
    final name = (quoteData['f58'] as String? ?? '').trim();
    final price = _number(quoteData['f43']);
    if (price <= 0) throw Exception('最新价无效');
    final open = _number(quoteData['f46']);
    final changePercent = _number(quoteData['f170']);
    final previousClose = _number(quoteData['f60']);

    final klineJson = jsonDecode(
      utf8.decode(klineResponse.bodyBytes),
    ) as Map<String, dynamic>;
    final data = klineJson['data'] as Map<String, dynamic>?;
    final rows = (data?['klines'] as List?)?.whereType<String>().toList() ?? [];
    if (rows.isEmpty) throw Exception('未获取到日 K 数据');
    final parsed = rows
        .map((row) => row.split(','))
        .where((parts) => parts.length >= 3)
        .toList();
    final closes = parsed
        .map((parts) => double.tryParse(parts[2]))
        .whereType<double>()
        .toList();
    if (closes.length < 20) throw Exception('日 K 数据不足以计算 MA20');
    final ma20 =
        closes.sublist(closes.length - 20).reduce((a, b) => a + b) / 20;

    return MarketData(
      price: price,
      ma20: ma20,
      date: parsed.last.first,
      name: name.isEmpty ? symbol : name,
      changePercent: changePercent,
      previousClose: previousClose > 0 ? previousClose : null,
      openPrice: open > 0 ? open : null,
      highPrice: _number(quoteData['f44']) > 0
          ? _number(quoteData['f44'])
          : null,
      lowPrice: _number(quoteData['f45']) > 0
          ? _number(quoteData['f45'])
          : null,
    );
  }

  Future<http.Response> _getMarketResponse(Uri uri) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await _httpClient
            .get(uri)
            .timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) return response;
        if (attempt == 2) {
          throw Exception('行情接口暂不可用（HTTP ${response.statusCode}）');
        }
      } on http.ClientException {
        if (attempt == 2) throw Exception('行情服务器连接中断，请检查网络后重试');
      } on FormatException {
        if (attempt == 2) throw Exception('行情接口返回数据格式异常，请稍后重试');
      } on Exception catch (error) {
        if (attempt == 2) rethrow;
        // Retry transient request and timeout failures before reporting them.
        if (!error.toString().contains('TimeoutException')) rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
    }
    throw Exception('行情请求失败，请稍后重试');
  }

  Future<void> _refreshMarketData() async {
    _dismissKeyboard();
    if (!_ready || _loading) return;
    setState(() {
      _loading = true;
      _marketError = '';
    });

    try {
      final market = await _fetchMarketData(_selectedSymbol);
      final profile = _profile;
      profile
        ..name = market.name
        ..price = double.parse(market.price.toStringAsFixed(2))
        ..changePercent = market.changePercent
        ..previousClose = market.previousClose
        ..openPrice = market.openPrice
        ..highPrice = market.highPrice
        ..lowPrice = market.lowPrice
        ..ma20 = double.parse(market.ma20.toStringAsFixed(2))
        ..dataDate = market.date
        ..lastUpdatedAt = _nowText();
      await _persist();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        setState(() {
          _marketError =
              '行情同步失败，当前显示本地数据。${error.toString().replaceFirst('Exception: ', '')}';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectStock(String symbol) async {
    _dismissKeyboard();
    if (symbol == _selectedSymbol) return;
    setState(() {
      _selectedSymbol = symbol;
      _marketError = '';
    });
    _syncInputControllers();
    await _persist();
    await _refreshMarketData();
  }

  Future<void> _addStock() async {
    _dismissKeyboard();
    final symbol = _newStockController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(symbol)) {
      _snack('请输入 6 位 A 股代码');
      return;
    }
    if (!_profiles.containsKey(symbol)) {
      _profiles[symbol] = StockProfile(symbol: symbol, name: symbol);
    }
    _newStockController.clear();
    await _selectStock(symbol);
  }

  Future<void> _deleteCurrentStock() async {
    _dismissKeyboard();
    if (_profiles.length <= 1) {
      _snack('至少保留一只股票，暂时不能删除最后一个标的');
      return;
    }

    final profile = _profile;
    final currentSymbol = _selectedSymbol;
    final symbols = _profiles.keys.toList();
    final currentIndex = symbols.indexOf(currentSymbol);
    final fallbackSymbol = currentIndex > 0
        ? symbols[currentIndex - 1]
        : symbols[1];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除当前股票'),
        content: Text('确认删除 ${profile.name}（${profile.symbol}）的本地策略、日志和快照吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _profiles.remove(currentSymbol);
      _selectedSymbol = fallbackSymbol;
      _marketError = '';
    });
    _syncInputControllers();
    await _persist();
    await _refreshMarketData();
    _snack('已删除 ${profile.name} ${profile.symbol}');
  }

  void _applyBulk() {
    _dismissKeyboard();
    final tokens = _bulkController.text
        .trim()
        .split(RegExp(r'[\n,，\s\t]+'))
        .where((item) => item.isNotEmpty)
        .toList();
    if (tokens.length != 2) {
      _snack('格式应为：持仓,成本价');
      return;
    }
    final holdings = int.tryParse(tokens[0]);
    final cost = double.tryParse(tokens[1]);
    if (holdings == null || holdings < 0 || cost == null || cost < 0) {
      _snack('请确认持仓和成本价有效');
      return;
    }
    _holdingsController.text = '$holdings';
    _costController.text = cost.toStringAsFixed(2);
    _bulkController.clear();
    _snack('已应用持仓数据，请点击更新策略');
  }

  Future<void> _updateStrategy() async {
    _dismissKeyboard();
    final price = _profile.price;
    final holdings = int.tryParse(_holdingsController.text.trim());
    final cost = double.tryParse(_costController.text.trim());
    if (price == null || _profile.ma20 == null) {
      _snack('请先刷新行情');
      return;
    }
    if (holdings == null || holdings < 0 || cost == null || cost < 0) {
      _snack('请填写有效的持仓和成本价');
      return;
    }
    if (holdings > 0 && cost == 0) {
      _snack('有持仓时，成本价不能为 0');
      return;
    }

    final base = price;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_profile.basePrice == null ? '建立这一页的基准' : '更新这一页'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '以最新价 ${_money(base)} 元作为新基准。旧基准 ${_profile.basePrice == null ? '尚未建立' : _money(_profile.basePrice!)} 不再用于这一页。每档 $_gridShares 股。',
            ),
            const SizedBox(height: 12),
            for (final level in const [
              ('卖出 +6%', 1.06),
              ('卖出 +4%', 1.04),
              ('卖出 +2%', 1.02),
              ('买入 -2%', .98),
              ('买入 -4%', .96),
              ('买入 -6%', .94),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('${level.$1}   ${_money(base * level.$2)} 元'),
              ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('modal-close'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('先不动'),
          ),
          FilledButton(
            key: const Key('update-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('盖下新基准'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final profile = _profile;
    profile
      ..holdings = holdings
      ..costPrice = cost
      ..basePrice = price
      ..lastUpdatedAt = _nowText();
    _addStrategyLog(
      '策略更新',
      '${_signalText()}；持仓 $holdings 股；成本价 ${cost.toStringAsFixed(2)}',
    );
    _saveSnapshot();
    _persist();
    setState(() {});
    _snack('新基准已更新');
  }

  void _submitTrade() {
    _dismissKeyboard();
    final price = double.tryParse(_tradePriceController.text.trim());
    final shares = int.tryParse(_tradeSharesController.text.trim());
    if (price == null || price <= 0 || shares == null || shares <= 0) {
      _snack('成交价必须大于 0，股数必须是正整数');
      return;
    }
    if (shares % _lotSize != 0) {
      _snack('为符合 A 股整手规则，股数请输入 100 的整数倍');
      return;
    }

    final profile = _profile;
    if (_tradeAction == '买入') {
      profile
        ..costPrice = profile.holdings + shares == 0
            ? 0
            : ((profile.totalCost + price * shares) /
                      (profile.holdings + shares))
                  .toDouble()
        ..holdings += shares;
    } else {
      if (shares > profile.holdings) {
        _snack('卖出股数不能超过当前持仓 ${profile.holdings} 股');
        return;
      }
      final profit = (price - profile.costPrice) * shares;
      profile
        ..realizedPnl += profit
        ..holdings -= shares
        ..costPrice = profile.holdings == 0 ? 0 : profile.costPrice;
      profile.tradeLogs.insert(
        0,
        TradeLog(
          time: _nowText(),
          action: '卖出',
          price: price,
          shares: shares,
          profit: profit,
        ),
      );
    }

    if (_tradeAction == '买入') {
      profile.tradeLogs.insert(
        0,
        TradeLog(
          time: _nowText(),
          action: '买入',
          price: price,
          shares: shares,
          profit: 0,
        ),
      );
    }
    if (profile.tradeLogs.length > 100) {
      profile.tradeLogs.removeLast();
    }
    _syncInputControllers();
    _tradePriceController.clear();
    _tradeSharesController.clear();
    _persist();
    setState(() {});
    _snack('成交记录已保存');
  }

  void _saveSnapshot() {
    final profile = _profile;
    if (profile.price == null ||
        profile.ma20 == null ||
        profile.basePrice == null) {
      return;
    }
    profile.snapshots.insert(
      0,
      SnapshotRecord(
        id: '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}',
        dataDate: profile.dataDate,
        price: profile.price!,
        ma20: profile.ma20!,
        holdings: profile.holdings,
        costPrice: profile.costPrice,
        basePrice: profile.basePrice!,
        createdAt: _nowText(),
      ),
    );
    if (profile.snapshots.length > 30) profile.snapshots.removeLast();
  }

  void _loadSnapshot(SnapshotRecord item) {
    _dismissKeyboard();
    final profile = _profile;
    profile
      ..dataDate = item.dataDate
      ..price = item.price
      ..ma20 = item.ma20
      ..holdings = item.holdings
      ..costPrice = item.costPrice
      ..basePrice = item.basePrice
      ..lastUpdatedAt = _nowText();
    _syncInputControllers();
    _addStrategyLog('载入快照', '已载入 ${item.dataDate} 的录入数据');
    _persist();
    setState(() {});
  }

  void _resetAccount() {
    _dismissKeyboard();
    final profile = _profile;
    profile
      ..holdings = 0
      ..costPrice = 0
      ..realizedPnl = 0;
    _syncInputControllers();
    _addStrategyLog('账户重置', '已清空当前标的持仓、成本和已实现盈亏');
    _persist();
    setState(() {});
  }

  void _addStrategyLog(String action, String detail) {
    _profile.strategyLogs.insert(
      0,
      StrategyLog(time: _nowText(), action: action, detail: detail),
    );
    if (_profile.strategyLogs.length > 100) {
      _profile.strategyLogs.removeLast();
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _dismissKeyboard() {
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.hasFocus ?? false) {
      focus?.unfocus();
    }
  }

  String _signalText() {
    final profile = _profile;
    if (profile.price == null || profile.ma20 == null) return '等待输入';
    return profile.price! > profile.ma20! ? '可买入' : '暂停买入';
  }

  double get _unrealizedPnl {
    final profile = _profile;
    if (profile.price == null) return 0;
    return (profile.price! - profile.costPrice) * profile.holdings;
  }

  List<GridLevel> get _gridLevels {
    final base = _profile.basePrice;
    return [
      GridLevel('+2%', base == null ? null : base * 1.02, true),
      GridLevel('+4%', base == null ? null : base * 1.04, true),
      GridLevel('+6%', base == null ? null : base * 1.06, true),
      GridLevel('-2%', base == null ? null : base * .98, false),
      GridLevel('-4%', base == null ? null : base * .96, false),
      GridLevel('-6%', base == null ? null : base * .94, false),
    ];
  }

  Map<String, dynamic> get _advisor {
    final profile = _profile;
    final current = profile.price;
    final base = profile.basePrice;
    final ma = profile.ma20;
    if (current == null || base == null || ma == null) {
      return {
        'tone': 'neutral',
        'badge': '等待策略基准',
        'title': '先刷新行情并更新策略',
        'reason': '建议器需要当前行情、MA20 和已保存的基准价。',
        'shares': 0,
        'amount': '--',
        'next': '--',
        'hint': '建立有效基准后生成建议。',
      };
    }

    final sells = _gridLevels.where((level) {
      return level.isSell && level.price != null && current >= level.price!;
    }).toList();
    final buys = _gridLevels.where((level) {
      return !level.isSell && level.price != null && current <= level.price!;
    }).toList();
    final availableSell = (profile.holdings ~/ _lotSize) * _lotSize;
    final signalBuy = current > ma;

    if (sells.isNotEmpty) {
      final planned = sells.length * _gridShares;
      final shares = min(planned, availableSell);
      return {
        'tone': 'danger',
        'badge': shares > 0 ? '建议减仓' : '卖点已到',
        'title': shares > 0 ? '已触发 ${sells.length} 档卖出网格' : '持仓不足，当前不可卖出',
        'reason':
            '当前价 ${_money(current)} 已到达 ${sells.map((e) => e.label).join(' / ')} 卖出位。',
        'shares': shares,
        'amount': shares > 0 ? '${_money(shares * current)} 元' : '--',
        'next': _nextLevel(current, true),
        'hint': '按每档 $_gridShares 股，A 股卖出按整手估算。',
      };
    }
    if (buys.isNotEmpty) {
      final shares = buys.length * _gridShares;
      final paused = !signalBuy;
      return {
        'tone': paused ? 'warning' : 'success',
        'badge': paused ? '暂缓加仓' : '建议加仓',
        'title': '已触发 ${buys.length} 档买入网格',
        'reason': paused
            ? '当前价已进入买入区，但仍低于 MA20，暂不建议机械加仓。'
            : '当前价已进入买入区，同时满足 MA20 过滤条件。',
        'shares': shares,
        'amount': '${_money(shares * current)} 元',
        'next': _nextLevel(current, false),
        'hint': '这里只估算占资，未扣手续费、滑点和可用资金。',
      };
    }
    return {
      'tone': 'neutral',
      'badge': '继续观察',
      'title': '当前未触发新的档位',
      'reason': '当前价仍在网格区间内，等待接近下一档位。',
      'shares': 0,
      'amount': '--',
      'next': _nextLevel(current, true),
      'hint': '默认单格执行 $_gridShares 股。',
    };
  }

  String _nextLevel(double current, bool preferSell) {
    final levels = preferSell
        ? _gridLevels.where((level) => level.isSell)
        : _gridLevels.where((level) => !level.isSell);
    final next = preferSell
        ? levels
              .where((level) => level.price != null && current < level.price!)
              .firstOrNull
        : levels
              .where((level) => level.price != null && current > level.price!)
              .lastOrNull;
    if (next != null) return '${next.label} · ${_money(next.price!)}';
    return preferSell ? '上方网格已触发' : '下方网格已触发';
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return Scaffold(
        backgroundColor: LedgerPalette.canvas,
        body: Center(
          child: CircularProgressIndicator(color: LedgerPalette.redSignal),
        ),
      );
    }
    final p = _profile;
    return LedgerPageFrame(
      drawer: const AppFeatureDrawer(selectedRoute: '/grid'),
      selectedRoute: '/grid',
      pageLabel:
          '网格策略 / ${p.dataDate.length >= 10 ? p.dataDate.substring(5, 10) : p.dataDate} 15:00',
      pageNumber: '第 ${_pageNumber(p.symbol)} 页',
      trailingLabel: '刷新',
      onTrailing: _loading ? null : _refreshMarketData,
      primaryLabel: '更新这一页',
      onPrimary: _updateStrategy,
      secondaryLabel: '记录与快照',
      onSecondary: _showRecordsSheet,
      footerNote: '规则提示，不构成投资建议。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildLedgerStockSelector(),
          const SizedBox(height: 7),
          _buildLedgerQuote(),
          if (_marketError.isNotEmpty) ...[
            const SizedBox(height: 5),
            _ledgerInlineNote(_marketError, LedgerPalette.redSignal),
          ],
          const SizedBox(height: 4),
          _buildLedgerJudgment(),
          if (p.basePrice == null) ...[
            const SizedBox(height: 10),
            _ledgerEmptyGrid(),
          ] else ...[
            const SizedBox(height: 6),
            _buildLedgerGridTable(),
            const SizedBox(height: 7),
            _buildLedgerHoldings(),
          ],
          const SizedBox(height: 14),
          _buildAccountCard(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  int _pageNumber(String symbol) => switch (symbol) {
    '600326' => 13,
    '002639' => 14,
    _ => 12,
  };

  Widget _buildLedgerStockSelector() => Row(
    children: [
      for (final p in _profiles.values)
        Expanded(
          child: InkWell(
            key: Key('grid-sym-${p.symbol}'),
            onTap: () => _selectStock(p.symbol),
            onLongPress: _showStockActions,
            child: Container(
              padding: const EdgeInsets.fromLTRB(2, 5, 2, 4),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: p.symbol == _selectedSymbol
                        ? LedgerPalette.foreground
                        : LedgerPalette.rule,
                    width: p.symbol == _selectedSymbol ? 2 : 1,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: LedgerPalette.foreground,
                      fontSize: 11,
                      fontWeight: p.symbol == _selectedSymbol
                          ? FontWeight.w700
                          : FontWeight.normal,
                    ),
                  ),
                  Text(
                    p.symbol,
                    style: TextStyle(
                      color: LedgerPalette.secondary,
                      fontFamily: 'monospace',
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      IconButton(
        key: const Key('grid-add-stock'),
        tooltip: '添加股票',
        onPressed: _showStockActions,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
        padding: EdgeInsets.zero,
        icon: Icon(Icons.add, size: 19, color: LedgerPalette.foreground),
      ),
    ],
  );

  Widget _buildLedgerQuote() {
    final p = _profile;
    final price = p.price;
    final change =
        p.changePercent ??
        (price != null && p.previousClose != null && p.previousClose! > 0
            ? (price / p.previousClose! - 1) * 100
            : null);
    final deviation = price == null || p.ma20 == null || p.ma20 == 0
        ? null
        : (price / p.ma20! - 1) * 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              price == null ? '—' : _money(price),
              style: TextStyle(
                color: LedgerPalette.foreground,
                fontFamily: 'monospace',
                fontSize: 33,
                height: 1.05,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            if (change != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${change > 0 ? '+' : ''}${change.toStringAsFixed(2)}%',
                  style: TextStyle(
                    color: change < 0
                        ? LedgerPalette.greenSignal
                        : LedgerPalette.redSignal,
                    fontFamily: 'monospace',
                    fontSize: 13,
                  ),
                ),
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                '收盘价',
                style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Expanded(
              child: Text(
                '昨收 ${p.previousClose == null ? '—' : _money(p.previousClose!)} / 高 ${p.highPrice == null ? '—' : _money(p.highPrice!)} / 低 ${p.lowPrice == null ? '—' : _money(p.lowPrice!)}',
                style: TextStyle(
                  color: LedgerPalette.secondary,
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Text(
              'MA20 ${p.ma20 == null ? '—' : _money(p.ma20!)}  ${deviation == null ? '' : '${deviation > 0 ? '+' : ''}${deviation.toStringAsFixed(1)}%'}',
              style: TextStyle(
                color: LedgerPalette.secondary,
                fontSize: 10,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Divider(height: 1, color: LedgerPalette.rule),
      ],
    );
  }

  Widget _buildLedgerJudgment() {
    final p = _profile;
    final advice = _advisor;
    final current = p.price;
    final triggered = current == null || p.basePrice == null
        ? <GridLevel>[]
        : _gridLevels.where((level) {
            if (level.price == null) return false;
            return level.isSell
                ? current >= level.price!
                : current <= level.price!;
          }).toList();
    final sellTriggered = triggered.any((level) => level.isSell);
    final buyTriggered = triggered.any((level) => !level.isSell);
    final belowMa = current != null && p.ma20 != null && current <= p.ma20!;
    final heading = p.basePrice == null
        ? '尚未建基准'
        : sellTriggered
        ? ((advice['shares'] as int? ?? 0) > 0 ? '可以减仓' : '暂时不能卖')
        : buyTriggered
        ? (belowMa ? '先不加' : '可以加仓')
        : '继续观察';
    final headline = RichText(
      key: const Key('grid-verdict'),
      text: TextSpan(
        style: TextStyle(
          color: LedgerPalette.foreground,
          fontSize: 40,
          height: 1.04,
          fontWeight: FontWeight.w900,
          letterSpacing: -1.2,
        ),
        children: [
          TextSpan(text: heading),
          TextSpan(
            text: '。',
            style: TextStyle(color: LedgerPalette.redSignal),
          ),
        ],
      ),
    );
    final reason = p.basePrice == null
        ? '先更新行情，再建立这一页的网格基准。'
        : sellTriggered
        ? '卖出档已触发，按每档 500 股累计，并受可卖整手持仓限制。'
        : buyTriggered && belowMa
        ? '${triggered.where((level) => !level.isSell).length} 档买点已到，但现价还在 MA20 之下。触发只作记录，不等加仓许可。'
        : buyTriggered
        ? '买入档已触发，现价高于 MA20；规则建议可以加仓。'
        : '当前价格仍在网格档位之间，等待接近下一档。';
    final count = triggered.length;
    final units = advice['shares'] as int? ?? 0;
    final amount = current == null || units == 0
        ? '—'
        : '约 ¥${_money(units * current)}';
    final status = sellTriggered
        ? ((advice['shares'] as int? ?? 0) > 0 ? '建议减仓' : '持仓不足')
        : buyTriggered
        ? (belowMa ? '暂缓加仓' : '建议加仓')
        : '继续观察';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '这一页的判断',
              style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
            ),
            const Spacer(),
            Text(
              'MA20 ${p.ma20 == null ? '—' : _money(p.ma20!)}',
              style: TextStyle(
                color: LedgerPalette.secondary,
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
        const SizedBox(height: 1),
        headline,
        Container(
          width: 72,
          height: 2,
          color: LedgerPalette.redSignal,
          margin: const EdgeInsets.only(top: 2, bottom: 5),
        ),
        Text(
          reason,
          style: TextStyle(
            color: LedgerPalette.ink2,
            fontSize: 12,
            height: 1.42,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(
                count == 0
                    ? '未触发 / ${_nextLevel(current ?? 0, true)}'
                    : '$count 档 / $units 股 / $amount',
                style: TextStyle(
                  color: LedgerPalette.secondary,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            Text(
              status,
              style: TextStyle(
                color: status == '继续观察'
                    ? LedgerPalette.secondary
                    : LedgerPalette.redSignal,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _ledgerEmptyGrid() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Divider(height: 1, color: LedgerPalette.rule),
      const SizedBox(height: 20),
      Text(
        '尚未建立网格基准',
        style: TextStyle(
          color: LedgerPalette.foreground,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        '这只标的目前没有持仓与网格记录。更新这一页后，会以当前价建立六档。',
        style: TextStyle(color: LedgerPalette.secondary, fontSize: 12),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          key: const Key('grid-build-inline'),
          onPressed: _updateStrategy,
          child: const Text('更新这一页'),
        ),
      ),
    ],
  );

  Widget _buildLedgerGridTable() {
    final sorted = _gridLevels.toList()
      ..sort((a, b) => (b.price ?? 0).compareTo(a.price ?? 0));
    final p = _profile;
    final current = p.price;
    var currentInserted = false;
    final rows = <Widget>[];
    for (var i = 0; i < sorted.length; i++) {
      final level = sorted[i];
      rows.add(_ledgerGridRow(level));
      if (i == 2) {
        rows.add(_ledgerBaseRow());
      }
      if (current != null && i < sorted.length - 1) {
        final nextPrice = sorted[i + 1].price;
        if (!currentInserted &&
            nextPrice != null &&
            level.price != null &&
            current <= level.price! &&
            current >= nextPrice) {
          rows.add(_ledgerCurrentRow(sorted[i].label, sorted[i + 1].label));
          currentInserted = true;
        }
      }
    }
    if (!currentInserted && current != null && sorted.isNotEmpty) {
      final last = sorted.last.price;
      if (last != null && current < last) {
        rows.add(_ledgerCurrentRow(sorted.last.label, '下方'));
      }
    }
    final triggered = current == null
        ? 0
        : _gridLevels.where((level) {
            if (level.price == null) return false;
            return level.isSell
                ? current >= level.price!
                : current <= level.price!;
          }).length;
    return Column(
      children: [
        Divider(height: 1, color: LedgerPalette.rule),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              _ledgerCell('档位', 43),
              _ledgerCell('', 24),
              const Expanded(child: Text('价格', textAlign: TextAlign.right)),
              _ledgerCell('股数', 54, align: TextAlign.right),
              _ledgerCell('记录', 50, align: TextAlign.right),
            ],
          ),
        ),
        ...rows,
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '六档等距 ±2%，每档 $_gridShares 股。',
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 10,
                  ),
                ),
              ),
              Text(
                '已触发 $triggered 档',
                style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ledgerCell(
    String text,
    double width, {
    TextAlign align = TextAlign.left,
  }) => SizedBox(
    width: width,
    child: Text(
      text,
      textAlign: align,
      style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
    ),
  );

  Widget _ledgerGridRow(GridLevel level) {
    final p = _profile;
    final price = level.price;
    final current = p.price;
    final hit =
        price != null &&
        current != null &&
        (level.isSell ? current >= price : current <= price);
    final status = hit
        ? '已触发'
        : level.isSell
        ? '未触发'
        : '未到';
    return Container(
      height: 25,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: LedgerPalette.rule.withValues(alpha: .75)),
        ),
      ),
      child: Row(
        children: [
          _ledgerCell(level.label, 43),
          _ledgerCell(level.isSell ? '卖' : '买', 24),
          Expanded(
            child: Text(
              price == null ? '—' : _money(price),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: LedgerPalette.foreground,
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _ledgerCell('$_gridShares 股', 54, align: TextAlign.right),
          SizedBox(
            width: 50,
            child: Text(
              status,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: hit
                    ? (level.isSell
                          ? LedgerPalette.redSignal
                          : LedgerPalette.greenSignal)
                    : LedgerPalette.secondary,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ledgerBaseRow() => Container(
    height: 27,
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(
          color: LedgerPalette.foreground.withValues(alpha: .7),
          width: 1,
        ),
        bottom: BorderSide(
          color: LedgerPalette.foreground.withValues(alpha: .7),
          width: 1,
        ),
      ),
    ),
    child: Row(
      children: [
        _ledgerCell('基准', 43),
        _ledgerCell('', 24),
        Expanded(
          child: Text(
            _money(_profile.basePrice!),
            textAlign: TextAlign.right,
            style: TextStyle(
              color: LedgerPalette.foreground,
              fontFamily: 'monospace',
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _ledgerCell('', 54),
        _ledgerCell('11-28', 50, align: TextAlign.right),
      ],
    ),
  );

  Widget _ledgerCurrentRow(String above, String below) => Container(
    height: 25,
    decoration: BoxDecoration(
      border: Border.symmetric(
        horizontal: BorderSide(
          color: LedgerPalette.greenSignal.withValues(alpha: .6),
        ),
      ),
    ),
    child: Row(
      children: [
        Icon(Icons.arrow_right_alt, size: 14, color: LedgerPalette.greenSignal),
        Expanded(
          child: Text(
            '现价 ${_money(_profile.price!)} 在 $above 与 $below 之间',
            style: TextStyle(color: LedgerPalette.greenSignal, fontSize: 10),
          ),
        ),
      ],
    ),
  );

  Widget _buildLedgerHoldings() {
    final p = _profile;
    final pnl = _unrealizedPnl;
    final stamp = _advisor['badge'] as String? ?? '暂缓加仓';
    return Column(
      children: [
        Divider(height: 1, color: LedgerPalette.rule),
        Padding(
          padding: const EdgeInsets.only(top: 7, bottom: 4),
          child: Row(
            children: [
              Text(
                '持仓摘要',
                style: TextStyle(
                  color: LedgerPalette.foreground,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '可卖 ${(p.holdings ~/ _lotSize) * _lotSize} 股',
                style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
              ),
            ],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  _ledgerPositionRow('持股', '${p.holdings} 股'),
                  _ledgerPositionRow('成本', '${_money(p.costPrice)} 元'),
                  _ledgerPositionRow(
                    '未实现',
                    '${pnl > 0 ? '+' : ''}${_money(pnl)}',
                    color: pnl < 0
                        ? LedgerPalette.greenSignal
                        : LedgerPalette.foreground,
                  ),
                  _ledgerPositionRow(
                    '已实现',
                    '${p.realizedPnl > 0 ? '+' : ''}${_money(p.realizedPnl)}',
                    color: p.realizedPnl > 0
                        ? LedgerPalette.redSignal
                        : LedgerPalette.foreground,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Transform.rotate(
              angle: -.055,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: LedgerPalette.redSignal,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  stamp,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: LedgerPalette.redSignal,
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        Divider(height: 8, color: LedgerPalette.rule),
      ],
    );
  }

  Widget _ledgerPositionRow(String label, String value, {Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: color ?? LedgerPalette.foreground,
                fontSize: 11,
                fontFamily: 'monospace',
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );

  Widget _ledgerInlineNote(String message, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text(message, style: TextStyle(color: color, fontSize: 10)),
  );

  String get _riskMessage {
    final profile = _profile;
    if (profile.price == null || profile.ma20 == null || profile.ma20 == 0) {
      return '';
    }
    final deviation =
        ((profile.price! - profile.ma20!).abs() / profile.ma20!) * 100;
    return deviation >= 5
        ? '当前价格偏离 MA20 ${deviation.toStringAsFixed(2)}%，不建议仅凭单一信号下单。'
        : '';
  }

  Widget _buildStockSelector() {
    return Column(
      children: [
        SizedBox(
          height: 38,
          child: Row(
            children: [
              for (final profile in _profiles.values)
                Expanded(
                  child: InkWell(
                    onTap: () => _selectStock(profile.symbol),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: profile.symbol == _selectedSymbol
                                ? _ink
                                : _muted.withValues(alpha: .22),
                            width: profile.symbol == _selectedSymbol ? 2 : 1,
                          ),
                        ),
                      ),
                      child: Text(
                        '${profile.name}  ${profile.symbol}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: profile.symbol == _selectedSymbol
                              ? _ink
                              : _muted,
                          fontWeight: profile.symbol == _selectedSymbol
                              ? FontWeight.w700
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: '添加或删除标的',
                onPressed: _showStockActions,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.more_horiz, color: _muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showStockActions() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: appIsNight
          ? AppPalette.darkSurface
          : AppPalette.lightSurface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '标的管理',
                style: TextStyle(
                  color: _ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _newStockController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  hintText: '输入 6 位股票代码',
                  counterText: '',
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _addStock();
                      },
                      child: const Text('添加标的'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _deleteCurrentStock();
                      },
                      child: const Text('删除当前标的'),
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

  Widget _buildQuoteColumn() {
    final p = _profile;
    final price = p.price;
    final deviation = price == null || p.ma20 == null || p.ma20 == 0
        ? null
        : (price / p.ma20! - 1) * 100;
    final pnl = _unrealizedPnl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('现价', style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 3),
        FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(
            price == null ? '--' : _money(price),
            style: TextStyle(
              color: _ink,
              fontSize: 34,
              height: 1,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          p.lastUpdatedAt.isEmpty
              ? (p.dataDate.isEmpty ? '收盘行情' : p.dataDate)
              : '刷新 ${p.lastUpdatedAt}',
          style: TextStyle(color: _muted, fontSize: 11),
        ),
        Divider(height: 20, color: _muted.withValues(alpha: .25)),
        Text('MA20', style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 3),
        Text(
          p.ma20 == null ? '--' : _money(p.ma20!),
          style: TextStyle(
            color: _ink,
            fontSize: 20,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          deviation == null
              ? '均线读数'
              : '偏离 ${deviation >= 0 ? '+' : ''}${deviation.toStringAsFixed(1)}%',
          style: TextStyle(color: _muted, fontSize: 11),
        ),
        Divider(height: 20, color: _muted.withValues(alpha: .25)),
        Text('持仓 / 可卖', style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 3),
        Text(
          '${p.holdings} / ${p.holdings} 股',
          style: TextStyle(
            color: _ink,
            fontSize: 13,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 7),
        _quoteMetric('成本', '${_money(p.costPrice)} 元'),
        _quoteMetric(
          '浮盈亏',
          '${pnl >= 0 ? '+' : ''}${_money(pnl)} 元',
          valueColor: pnl >= 0 ? _red : _green,
        ),
        _quoteMetric(
          '已实现',
          '${p.realizedPnl >= 0 ? '+' : ''}${_money(p.realizedPnl)} 元',
          valueColor: p.realizedPnl >= 0 ? _red : _green,
        ),
        if (p.dataDate.endsWith('12-04') &&
            (p.price! - 14.99).abs() < .01 &&
            (p.ma20! - 15.45).abs() < .01) ...[
          const SizedBox(height: 8),
          Text('20 日收盘', style: TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 3),
          SizedBox(
            height: 28,
            child: CustomPaint(
              painter: _MiniClosePainter(
                _closeSeriesDec04,
                p.ma20 ?? 0,
                _ink,
                _muted,
                AppPalette.accent,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          Text(
            '高 16.87  /  低 14.06',
            style: TextStyle(
              color: _muted,
              fontSize: 10,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        const Spacer(),
        Text('基准', style: TextStyle(color: _muted, fontSize: 11)),
        Text(
          p.basePrice == null ? '未建立' : '${_money(p.basePrice!)} 元',
          style: TextStyle(
            color: _ink,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _quoteMetric(String label, String value, {Color? valueColor}) =>
      Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(
          children: [
            Text(label, style: TextStyle(color: _muted, fontSize: 11)),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  color: valueColor ?? _ink,
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildPriceRuler() => _GridPriceRuler(
    base: _profile.basePrice,
    price: _profile.price,
    ma20: _profile.ma20,
    levels: _gridLevels,
    foreground: _ink,
    muted: _muted,
    buy: AppPalette.buy,
    sell: AppPalette.sell,
    accent: AppPalette.accent,
  );

  Widget _buildGridDecision() {
    final advice = _advisor;
    final shares = advice['shares'] as int? ?? 0;
    final amount = advice['amount'] as String? ?? '--';
    final current = _profile.price;
    final triggeredLevels = current == null
        ? <GridLevel>[]
        : _gridLevels
              .where(
                (level) =>
                    level.price != null &&
                    (level.isSell
                        ? current >= level.price!
                        : current <= level.price!),
              )
              .toList();
    final triggeredCount = triggeredLevels.length;
    final triggered = triggeredCount > 0;
    final belowMa =
        _profile.price != null &&
        _profile.ma20 != null &&
        _profile.price! < _profile.ma20!;
    final message = belowMa ? '暂缓加仓' : (triggered ? '建议加仓' : '继续观察');
    return Container(
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _muted.withValues(alpha: .24))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                color: triggered ? AppPalette.buy : _muted,
              ),
              const SizedBox(width: 8),
              Text(
                triggered
                    ? '$triggeredCount 档${triggeredLevels.first.isSell ? '卖出' : '买入'}已触发'
                    : message,
                style: TextStyle(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (triggered)
                Text(
                  '$shares 股 / $amount',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '网格触发与 MA20 压制分别判断：${_profile.price == null ? '--' : _money(_profile.price!)} 元${belowMa ? ' 低于 ' : ' 高于 '}${_profile.ma20 == null ? '--' : _money(_profile.ma20!)} 元 MA20，$message。',
            style: TextStyle(color: _muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 4),
          Text('规则提示，不构成投资建议。', style: TextStyle(color: _muted, fontSize: 11)),
        ],
      ),
    );
  }

  Future<void> _showRecordsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: appIsNight
          ? AppPalette.darkCanvas
          : AppPalette.lightCanvas,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .56,
        minChildSize: .42,
        maxChildSize: .82,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(
            16,
            18,
            16,
            MediaQuery.viewInsetsOf(context).bottom + 28,
          ),
          children: [_buildRecordsCard()],
        ),
      ),
    );
  }

  Widget _buildAccountCard() {
    final profile = _profile;
    return _surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('账户与策略', '本地记录，不会上传交易账户'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _readonlyField(
                  label: '最新价',
                  value: profile.price == null ? '--' : _money(profile.price!),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _readonlyField(
                  label: 'MA20',
                  value: profile.ma20 == null ? '--' : _money(profile.ma20!),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _holdingsController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _dismissKeyboard(),
                  onTapOutside: (_) => _dismissKeyboard(),
                  decoration: const InputDecoration(
                    labelText: '当前持仓（股）',
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _costController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _dismissKeyboard(),
                  onTapOutside: (_) => _dismissKeyboard(),
                  decoration: const InputDecoration(
                    labelText: '持仓成本价',
                    prefixIcon: Icon(Icons.price_check_rounded),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bulkController,
            maxLines: 2,
            onTapOutside: (_) => _dismissKeyboard(),
            decoration: const InputDecoration(
              labelText: '一键粘贴持仓',
              hintText: '支持：2200,22.00',
              prefixIcon: Icon(Icons.content_paste_rounded),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _applyBulk,
                icon: const Icon(Icons.input_rounded, size: 18),
                label: const Text('应用粘贴'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _updateStrategy,
                  icon: const Icon(Icons.save_rounded, size: 18),
                  label: const Text('更新策略'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _summaryMetric('当前持仓', '${profile.holdings} 股'),
              _summaryMetric(
                '未实现盈亏',
                '${_unrealizedPnl >= 0 ? '+' : ''}${_money(_unrealizedPnl)}',
                color: _unrealizedPnl >= 0 ? _red : _green,
              ),
              _summaryMetric(
                '已实现盈亏',
                '${profile.realizedPnl >= 0 ? '+' : ''}${_money(profile.realizedPnl)}',
                color: profile.realizedPnl >= 0 ? _red : _green,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGridCard() {
    return _surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('网格价位', '单格默认 $_gridShares 股'),
          const SizedBox(height: 8),
          for (final level in _gridLevels) _gridLevelRow(level),
        ],
      ),
    );
  }

  Widget _gridLevelRow(GridLevel level) {
    final color = level.isSell ? _red : _green;
    final current = _profile.price;
    final hit =
        current != null &&
        level.price != null &&
        (level.isSell ? current >= level.price! : current <= level.price!);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _muted.withValues(alpha: .20))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            child: Text(
              level.isSell ? '卖出' : '买入',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(level.label, style: TextStyle(color: _muted)),
          ),
          Expanded(
            child: Text(
              level.price == null ? '--' : _money(level.price!),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: _ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 72,
            child: Text(
              hit ? '已触发' : '500 股',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: hit ? _amber : _muted,
                fontSize: 12,
                fontWeight: hit ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordsCard() {
    final profile = _profile;
    final tabs = ['成交', '快照', '日志'];
    final children = <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(
              '记录与快照',
              style: TextStyle(
                color: _ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.close, color: _muted),
          ),
        ],
      ),
      Row(
        children: [
          for (var index = 0; index < tabs.length; index++)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _recordsTab = index),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _recordsTab == index
                            ? _ink
                            : _muted.withValues(alpha: .25),
                        width: _recordsTab == index ? 2 : 1,
                      ),
                    ),
                  ),
                  child: Text(
                    '${tabs[index]} · ${index == 0
                        ? profile.tradeLogs.length
                        : index == 1
                        ? profile.snapshots.length
                        : profile.strategyLogs.length}',
                    style: TextStyle(
                      color: _recordsTab == index ? _ink : _muted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
    ];
    if (_recordsTab == 0) {
      children.addAll([
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _tradeAction,
                decoration: const InputDecoration(labelText: '动作'),
                items: const [
                  DropdownMenuItem(value: '买入', child: Text('买入')),
                  DropdownMenuItem(value: '卖出', child: Text('卖出')),
                ],
                onChanged: (value) =>
                    setState(() => _tradeAction = value ?? '买入'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _tradePriceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: '成交价'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _tradeSharesController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '股数'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _submitTrade,
            child: const Text('记录成交'),
          ),
        ),
        if (profile.tradeLogs.isEmpty)
          _emptyText('暂无成交记录')
        else
          ...profile.tradeLogs
              .take(3)
              .map(
                (log) => _logRow(
                  '${log.time}  ${log.action} ${_money(log.price)} × ${log.shares} 股',
                  log.profit == 0
                      ? '--'
                      : '${log.profit >= 0 ? '+' : ''}${_money(log.profit)}',
                  log.profit > 0 ? _red : (log.profit < 0 ? _green : _muted),
                ),
              ),
      ]);
    } else if (_recordsTab == 1) {
      children.add(
        Row(
          children: [
            const Spacer(),
            TextButton(
              onPressed: profile.snapshots.isEmpty
                  ? null
                  : () {
                      setState(() => profile.snapshots.clear());
                      _persist();
                    },
              child: const Text('清空快照'),
            ),
          ],
        ),
      );
      if (profile.snapshots.isEmpty) {
        children.add(_emptyText('暂无快照，更新策略后自动生成'));
      } else {
        children.addAll(
          profile.snapshots
              .take(3)
              .map(
                (item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${item.dataDate}  ${_money(item.price)} / MA20 ${_money(item.ma20)}',
                    style: TextStyle(color: _ink, fontSize: 13),
                  ),
                  subtitle: Text(
                    '持仓 ${item.holdings} 股 · 成本 ${_money(item.costPrice)} · 基准 ${_money(item.basePrice)}',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('载入快照'),
                          content: const Text('载入快照会覆盖当前对应数据。'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('取消'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('载入'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        _loadSnapshot(item);
                        if (mounted) Navigator.pop(context);
                      }
                    },
                    child: const Text('载入'),
                  ),
                ),
              ),
        );
      }
    } else {
      if (profile.strategyLogs.isEmpty) children.add(_emptyText('暂无策略日志'));
      children.addAll(
        profile.strategyLogs
            .take(3)
            .map(
              (log) =>
                  _logRow('${log.time}  ${log.action}', log.detail, _muted),
            ),
      );
      children.add(
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _resetAccount,
            child: const Text('重置账户'),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _surface({required Widget child, Color? color, Color? borderColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        color: color ?? LedgerPalette.canvas,
        border: Border.symmetric(
          horizontal: BorderSide(color: borderColor ?? LedgerPalette.rule),
        ),
      ),
      child: child,
    );
  }

  Widget _sectionLabel(String title, String subtitle) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          title,
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        Flexible(
          child: Text(
            subtitle,
            textAlign: TextAlign.right,
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _summaryMetric(String label, String value, {Color? color}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color ?? _ink,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _readonlyField({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _canvas,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _buildNotice(String text, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: .18)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _logRow(String title, String detail, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: _ink, fontSize: 12, height: 1.35),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              detail,
              textAlign: TextAlign.right,
              style: TextStyle(color: color, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyText(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text, style: TextStyle(color: _muted, fontSize: 12)),
    );
  }
}

String _money(double value) {
  final fixed = value.abs().toStringAsFixed(2).split('.');
  final grouped = fixed.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${value < 0 ? '−' : ''}$grouped.${fixed.last}';
}

String _formatDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

String _nowText() {
  final now = DateTime.now();
  final date = _formatDate(now);
  final hh = now.hour.toString().padLeft(2, '0');
  final mm = now.minute.toString().padLeft(2, '0');
  final ss = now.second.toString().padLeft(2, '0');
  return '$date $hh:$mm:$ss';
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
  T? get lastOrNull => isEmpty ? null : last;
}
