import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';
import 'feature_drawer.dart';
import 'ledger_widgets.dart';

class TurnoverScreenerPage extends StatefulWidget {
  const TurnoverScreenerPage({super.key, this.initialWatch = false});

  final bool initialWatch;

  @override
  State<TurnoverScreenerPage> createState() => _TurnoverScreenerPageState();
}

class _TurnoverCandidate {
  const _TurnoverCandidate({
    required this.code,
    required this.name,
    required this.price,
    required this.open,
    required this.changePercent,
    required this.turnover,
    required this.marketCap,
    required this.threshold,
    required this.date,
    required this.close,
    required this.ma5,
    required this.ma10,
    required this.ma20,
    required this.volumeMultiple,
    required this.change20,
    required this.position,
    required this.confirmed,
    required this.tomorrowCandidate,
    required this.reason,
    required this.highVolumeStall,
    this.klineAvailable = true,
  });

  final String code;
  final String name;
  final double price;
  final double? open;
  final double changePercent;
  final double turnover;
  final double marketCap;
  final double threshold;
  final String date;
  final double close;
  final double ma5;
  final double ma10;
  final double ma20;
  final double volumeMultiple;
  final double change20;
  final String position;
  final bool confirmed;
  final bool tomorrowCandidate;
  final String reason;
  final bool highVolumeStall;
  final bool klineAvailable;
}

class _WatchItem {
  _WatchItem({
    required this.code,
    required this.name,
    required this.scanDate,
    required this.close,
    required this.ma5,
    required this.ma10,
    this.status = '等待次日复核',
    this.checkedAt = '',
    this.latestPrice,
    this.checks = const [],
    this.error = '',
    this.consecutivePassDays = 0,
    this.lastPassedDate = '',
  });

  final String code;
  final String name;
  final String scanDate;
  final double close;
  final double ma5;
  final double ma10;
  String status;
  String checkedAt;
  double? latestPrice;
  List<Map<String, dynamic>> checks;
  String error;
  int consecutivePassDays;
  String lastPassedDate;

  Map<String, dynamic> toJson() => {
    'code': code,
    'name': name,
    'scanDate': scanDate,
    'close': close,
    'ma5': ma5,
    'ma10': ma10,
    'status': status,
    'checkedAt': checkedAt,
    'latestPrice': latestPrice,
    'checks': checks,
    'error': error,
    'consecutivePassDays': consecutivePassDays,
    'lastPassedDate': lastPassedDate,
  };

  factory _WatchItem.fromJson(Map<String, dynamic> json) => _WatchItem(
    code: json['code'] as String? ?? '',
    name: json['name'] as String? ?? '',
    scanDate: json['scanDate'] as String? ?? '',
    close: _num(json['close']),
    ma5: _num(json['ma5']),
    ma10: _num(json['ma10']),
    status: json['status'] as String? ?? '等待次日复核',
    checkedAt: json['checkedAt'] as String? ?? '',
    latestPrice: json['latestPrice'] == null ? null : _num(json['latestPrice']),
    checks: (json['checks'] as List? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(),
    error: json['error'] as String? ?? '',
    consecutivePassDays: _num(json['consecutivePassDays']).round(),
    lastPassedDate: json['lastPassedDate'] as String? ?? '',
  );
}

class _DailyBar {
  const _DailyBar(
    this.date,
    this.open,
    this.close,
    this.high,
    this.low,
    this.volume,
  );
  final String date;
  final double open;
  final double close;
  final double high;
  final double low;
  final double volume;
}

class _IntradayPoint {
  const _IntradayPoint(
    this.time,
    this.close,
    this.high,
    this.low,
    this.volume,
    this.amount,
  );
  final String time;
  final double close;
  final double high;
  final double low;
  final double volume;
  final double amount;
}

double _num(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? 0;
}

class _TurnoverScreenerPageState extends State<TurnoverScreenerPage> {
  static const _storageKey = 'turnover_screener_watchlist_v1';
  static const _green = Color(0xFF16865B);
  static const _red = Color(0xFFD14B4B);
  Color get _muted => appIsNight ? AppPalette.darkMuted : AppPalette.lightMuted;
  Color get _canvas =>
      appIsNight ? AppPalette.darkCanvas : AppPalette.lightCanvas;

  final _client = http.Client();
  final _scrollController = ScrollController();
  final _watchlist = <_WatchItem>[];
  final _rows = <_TurnoverCandidate>[];
  int get _confirmedToAddCount => _rows
      .where(
        (row) =>
            row.confirmed &&
            row.klineAvailable &&
            !_watchlist.any((item) => item.code == row.code),
      )
      .length;
  bool _loading = false;
  bool _refreshing = false;
  bool _showWatch = false;
  bool _showingDemoScan = true;
  String? _expandedWatchCode = '000158';
  String _progress = '';
  String _error = '';
  String _lastRefresh = '';
  double _smallCapThreshold = 8;
  double _midCapThreshold = 10;
  double _largeCapThreshold = 5;
  double _volumeMultipleThreshold = 1.5;
  int _maxCandidates = 24;
  int _scannedCount = 0;
  int _turnoverCount = 0;
  int _verifiedCount = 0;
  int _passedCount = 0;
  String _scanAt = '';

  void _seedDemoScan() {
    _rows
      ..clear()
      ..addAll([
        _demoCandidate(
          '000158',
          '常山北明',
          24.19,
          8.18,
          32.39,
          384.78,
          6.55,
          20.43,
          17.11,
          14.41,
          117.7,
          '放量上涨',
        ),
        _demoCandidate(
          '600839',
          '四川长虹',
          8.60,
          9.97,
          16.38,
          396.89,
          3.06,
          7.65,
          6.76,
          6.00,
          67.6,
          '涨停放量',
        ),
        _demoCandidate(
          '002131',
          '利欧股份',
          4.59,
          4.32,
          20.82,
          268.74,
          3.54,
          4.19,
          3.95,
          3.98,
          7.7,
          '低位平台突破',
        ),
        _demoCandidate(
          '002261',
          '拓维信息',
          32.36,
          4.79,
          31.15,
          370.88,
          3.86,
          29.44,
          25.02,
          23.56,
          48.7,
          '上涨途中整理后放量',
        ),
        _demoCandidate(
          '300339',
          '润和软件',
          42.40,
          .95,
          17.65,
          329.74,
          3.20,
          41.94,
          35.86,
          33.11,
          35.8,
          '高位放量滞涨',
          failed: true,
        ),
        _demoCandidate(
          '002639',
          '雪人集团',
          12.05,
          -8.02,
          11.28,
          79.55,
          .77,
          12.70,
          12.50,
          13.54,
          -16.9,
          '下跌趋势放量',
          failed: true,
        ),
      ]);
    _scannedCount = 5428;
    _turnoverCount = 337;
    _verifiedCount = 24;
    _passedCount = 4;
    _scanAt = '2026-12-04 15:20';
  }

  _TurnoverCandidate _demoCandidate(
    String code,
    String name,
    double close,
    double change,
    double turnover,
    double marketCap,
    double ratio,
    double ma5,
    double ma10,
    double ma20,
    double change20,
    String position, {
    bool failed = false,
  }) => _TurnoverCandidate(
    code: code,
    name: name,
    price: close,
    open: null,
    changePercent: change,
    turnover: turnover,
    marketCap: marketCap,
    threshold: _threshold(marketCap),
    date: '2026-12-04',
    close: close,
    ma5: ma5,
    ma10: ma10,
    ma20: ma20,
    volumeMultiple: ratio,
    change20: change20,
    position: position,
    confirmed: !failed,
    tomorrowCandidate: !failed,
    reason: position,
    highVolumeStall: position == '高位放量滞涨',
  );

  List<_WatchItem> _demoWatchlist() => [
    _demoWatch('000158', '常山北明', 24.19, 20.43, 17.11, 24.86, 24.51, 24.08, 2, [
      true,
      true,
      true,
      true,
      true,
    ]),
    _demoWatch('002131', '利欧股份', 4.59, 4.19, 3.95, 4.68, 4.62, 4.52, 1, [
      true,
      true,
      true,
      true,
      true,
    ]),
    _demoWatch('600839', '四川长虹', 8.60, 7.65, 6.76, 8.55, 8.62, 8.32, 0, [
      false,
      true,
      true,
      false,
      true,
    ]),
    _demoWatch('002261', '拓维信息', 32.36, 29.44, 25.02, 32.10, 32.45, 31.88, 0, [
      false,
      true,
      true,
      false,
      false,
    ]),
  ];

  _WatchItem _demoWatch(
    String code,
    String name,
    double close,
    double ma5,
    double ma10,
    double price,
    double vwap,
    double low,
    int passDays,
    List<bool> passed,
  ) {
    final labels = ['昨收', '昨 MA5', '昨 MA10', '分时均价', '日内低点'];
    final values = [close, ma5, ma10, vwap, low];
    final results = [
      price >= close ? '高于' : '低于',
      price >= ma5 ? '高于' : '低于',
      price >= ma10 ? '高于' : '低于',
      price >= vwap ? '高于' : '低于',
      low > 0 && price >= low * 1.02 ? '高于 2%' : '低于 2%',
    ];
    return _WatchItem(
      code: code,
      name: name,
      scanDate: '2026-12-04',
      close: close,
      ma5: ma5,
      ma10: ma10,
      latestPrice: price,
      status: passed.every((value) => value) ? '次日条件满足（候选）' : '条件未全部满足',
      consecutivePassDays: passDays,
      lastPassedDate: passDays == 0 ? '' : '2026-12-04',
      checks: List.generate(
        labels.length,
        (i) => {
          'label': labels[i],
          'value':
              '${price.toStringAsFixed(2)} / ${values[i].toStringAsFixed(2)}',
          'result': results[i],
          'passed': passed[i],
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _showWatch = widget.initialWatch;
    _seedDemoScan();
    _loadWatchlist();
  }

  @override
  void dispose() {
    _client.close();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadWatchlist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) {
        _watchlist.addAll(_demoWatchlist());
        await _saveWatchlist();
        if (mounted) setState(() {});
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _watchlist
          ..clear()
          ..addAll(
            decoded.whereType<Map>().map(
              (item) => _WatchItem.fromJson(Map<String, dynamic>.from(item)),
            ),
          );
        _expandedWatchCode = _watchlist.isEmpty ? null : _watchlist.first.code;
        if (mounted) setState(() {});
      }
    } catch (_) {
      // Keep the screen usable if local data is malformed.
    }
  }

  Future<void> _saveWatchlist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_watchlist.map((item) => item.toJson()).toList()),
    );
  }

  String _marketPrefix(String code) =>
      code.startsWith(RegExp(r'[569]')) ? '1' : '0';

  double _threshold(double marketCap) {
    if (marketCap < 50) return _smallCapThreshold;
    if (marketCap < 200) return _midCapThreshold;
    return _largeCapThreshold;
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await _client
            .get(
              uri,
              headers: const {
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
                'Accept': 'application/json, text/plain, */*',
                'Referer': 'https://quote.eastmoney.com/',
              },
            )
            .timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is! Map<String, dynamic>) {
            throw Exception('行情接口返回格式异常');
          }
          return decoded;
        }
        if (attempt == 2) {
          throw Exception('行情接口 HTTP ${response.statusCode}');
        }
      } on http.ClientException catch (error) {
        if (attempt == 2) {
          throw Exception('行情服务器连接中断（${uri.host}）：${error.message}');
        }
      } on Exception catch (error) {
        if (attempt == 2) rethrow;
        if (!error.toString().contains('TimeoutException')) rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
    }
    throw Exception('行情请求失败，请稍后重试');
  }

  Future<List<Map<String, dynamic>>> _fetchAllQuotes() async {
    const fields = 'f12,f14,f2,f3,f8,f21';
    const pageSize = 100;
    Uri pageUri(int page) =>
        Uri.https('push2.eastmoney.com', '/api/qt/clist/get', {
          'pn': '$page',
          'pz': '$pageSize',
          'po': '1',
          'np': '1',
          'fltt': '2',
          'invt': '2',
          'fid': 'f3',
          'fs': 'm:0+t:6,m:0+t:80,m:1+t:2,m:1+t:23',
          'fields': fields,
        });

    List<Map<String, dynamic>> parseRows(dynamic diff) {
      final values = diff is List
          ? diff
          : diff is Map
          ? diff.values.toList()
          : const <dynamic>[];
      return values
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    final firstData = (await _getJson(pageUri(1)))['data'];
    if (firstData is! Map<String, dynamic>) {
      throw Exception('全市场行情数据为空');
    }
    final quotes = parseRows(firstData['diff']);
    final total = _num(firstData['total']).toInt();
    if (quotes.isEmpty) throw Exception('全市场行情数据为空');
    final pageCount = total > 0 ? (total / pageSize).ceil() : 1;
    if (mounted) {
      setState(
        () => _progress = '获取全市场行情：${quotes.length}/${total > 0 ? total : '?'}',
      );
    }

    for (var firstPage = 2; firstPage <= pageCount; firstPage += 4) {
      final pages = List.generate(
        min(4, pageCount - firstPage + 1),
        (index) => firstPage + index,
      );
      final pageResults = await Future.wait(
        pages.map((page) async {
          final pageData = (await _getJson(pageUri(page)))['data'];
          if (pageData is! Map<String, dynamic>) {
            throw Exception('行情列表第 $page 页数据格式异常');
          }
          return parseRows(pageData['diff']);
        }),
      );
      quotes.addAll(pageResults.expand((rows) => rows));
      if (mounted) {
        setState(() => _progress = '获取全市场行情：${quotes.length}/$total');
      }
    }
    return quotes;
  }

  Future<List<_DailyBar>> _fetchDailyBars(String code) async {
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: 180));
    String apiDate(DateTime date) =>
        '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
    final uri = Uri.https('push2his.eastmoney.com', '/api/qt/stock/kline/get', {
      'secid': '${_marketPrefix(code)}.$code',
      'ut': '7eea3edcaed734bea9cbfc24409ed989',
      'fields1': 'f1,f2,f3,f4,f5,f6',
      'fields2': 'f51,f52,f53,f54,f55,f56,f57,f58,f59,f60,f61,f116',
      'klt': '101',
      'fqt': '1',
      'beg': apiDate(start),
      'end': apiDate(end),
    });
    final responseData = (await _getJson(uri))['data'];
    if (responseData is! Map<String, dynamic>) {
      throw Exception('日 K 接口未返回数据（secid ${_marketPrefix(code)}.$code）');
    }
    final data = responseData;
    final rows = data['klines'];
    if (rows is! List) {
      throw Exception('日 K 字段缺失（secid ${_marketPrefix(code)}.$code）');
    }
    return rows
        .whereType<String>()
        .map((row) {
          final parts = row.split(',');
          if (parts.length < 6) return null;
          return _DailyBar(
            parts[0],
            _num(parts[1]),
            _num(parts[2]),
            _num(parts[3]),
            _num(parts[4]),
            _num(parts[5]),
          );
        })
        .whereType<_DailyBar>()
        .toList();
  }

  Future<_TurnoverCandidate?> _evaluate(Map<String, dynamic> quote) async {
    final code = '${quote['f12'] ?? ''}';
    final name = '${quote['f14'] ?? code}';
    final marketCap = _num(quote['f21']) / 100000000;
    final turnover = _num(quote['f8']);
    final threshold = _threshold(marketCap);
    if (code.length != 6 || marketCap <= 0 || turnover < threshold) return null;
    final bars = await _fetchDailyBars(code);
    if (bars.length < 21) return null;
    final latest = bars.last;
    final previous = bars.sublist(bars.length - 21, bars.length - 1);
    final avgVol =
        previous.map((bar) => bar.volume).reduce((a, b) => a + b) /
        previous.length;
    final volumeMultiple = avgVol == 0 ? 0.0 : latest.volume / avgVol;
    final closes = bars.map((bar) => bar.close).toList();
    double mean(List<double> values) =>
        values.reduce((a, b) => a + b) / values.length;
    final ma5 = mean(closes.sublist(closes.length - 5));
    final ma10 = mean(closes.sublist(closes.length - 10));
    final ma20 = mean(closes.sublist(closes.length - 20));
    final change20 = (latest.close / closes[closes.length - 20] - 1) * 100;
    final change60 =
        (latest.close / closes[max(0, closes.length - 60).toInt()] - 1) * 100;
    final priorHigh = previous
        .map((bar) => bar.high)
        .reduce((a, b) => a > b ? a : b);
    final low60 = bars
        .sublist(max(0, bars.length - 60).toInt())
        .map((bar) => bar.low)
        .reduce((a, b) => a < b ? a : b);
    final downtrend = latest.close < ma20 && ma5 < ma10;
    final weakClose =
        latest.close < latest.open ||
        (latest.high - latest.close) / latest.high >= .03;
    var position = '量价观察';
    if (change60 >= 80 && weakClose) {
      position = '高位放量滞涨';
    } else if (downtrend) {
      position = '下跌趋势放量';
    } else if (latest.close <= low60 * 1.2 &&
        latest.close > priorHigh &&
        latest.close >= latest.open) {
      position = '低位平台突破';
    } else if (change20 >= 20 && change20 <= 40 && latest.close >= ma10) {
      position = '上涨途中整理';
    }
    final confirmed =
        volumeMultiple >= _volumeMultipleThreshold &&
        latest.close >= latest.open &&
        latest.close >= ma5 &&
        !downtrend &&
        position != '高位放量滞涨';
    final now = DateTime.now();
    final quoteDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final closeConfirmed = quoteDate == latest.date && now.hour >= 15;
    final tomorrowCandidate =
        closeConfirmed &&
        confirmed &&
        position != '高位放量滞涨' &&
        position != '下跌趋势放量';
    return _TurnoverCandidate(
      code: code,
      name: name,
      price: _num(quote['f2']),
      open: latest.open,
      changePercent: _num(quote['f3']),
      turnover: turnover,
      marketCap: marketCap,
      threshold: threshold,
      date: latest.date,
      close: latest.close,
      ma5: ma5,
      ma10: ma10,
      ma20: ma20,
      volumeMultiple: volumeMultiple,
      change20: change20,
      position: position,
      confirmed: confirmed,
      tomorrowCandidate: tomorrowCandidate,
      reason:
          '量能 ${volumeMultiple.toStringAsFixed(2)}x；MA5 ${latest.close >= ma5 ? '上方' : '下方'}；MA10 ${latest.close >= ma10 ? '上方' : '下方'}；20日涨幅 ${change20.toStringAsFixed(1)}%',
      highVolumeStall: position == '高位放量滞涨',
    );
  }

  _TurnoverCandidate _candidateWithUnavailableKline(
    Map<String, dynamic> quote,
    Object error,
  ) {
    final code = '${quote['f12'] ?? ''}';
    final marketCap = _num(quote['f21']) / 100000000;
    return _TurnoverCandidate(
      code: code,
      name: '${quote['f14'] ?? code}',
      price: _num(quote['f2']),
      open: _num(quote['f17']),
      changePercent: _num(quote['f3']),
      turnover: _num(quote['f8']),
      marketCap: marketCap,
      threshold: _threshold(marketCap),
      date: '',
      close: _num(quote['f2']),
      ma5: 0,
      ma10: 0,
      ma20: 0,
      volumeMultiple: 0,
      change20: 0,
      position: '日K不可用',
      confirmed: false,
      tomorrowCandidate: false,
      reason: '日 K 获取失败：${error.toString().replaceFirst('Exception: ', '')}',
      highVolumeStall: false,
      klineAvailable: false,
    );
  }

  Future<void> _runScreen() async {
    if (_loading) return;
    setState(() {
      _showingDemoScan = false;
      _loading = true;
      _error = '';
      _progress = '获取全市场行情…';
      _rows.clear();
      _scannedCount = 0;
      _turnoverCount = 0;
      _verifiedCount = 0;
      _passedCount = 0;
      _scanAt = _nowText();
    });
    try {
      final quotes = await _fetchAllQuotes();
      final turnoverCandidates =
          quotes.where((quote) {
            final cap = _num(quote['f21']) / 100000000;
            return cap > 0 && _num(quote['f8']) >= _threshold(cap);
          }).toList()..sort((a, b) {
            final capA = _num(a['f21']) / 100000000;
            final capB = _num(b['f21']) / 100000000;
            return (_num(b['f8']) - _threshold(capB)).compareTo(
              _num(a['f8']) - _threshold(capA),
            );
          });
      final selected = turnoverCandidates
          .take(_maxCandidates.clamp(1, 1000).toInt())
          .toList();
      if (mounted) {
        setState(() {
          _scannedCount = quotes.length;
          _turnoverCount = turnoverCandidates.length;
          _verifiedCount = selected.length;
        });
      }
      final evaluated = <_TurnoverCandidate>[];
      var dailyQuoteFailures = 0;
      var firstDailyQuoteError = '';
      for (var start = 0; start < selected.length; start += 5) {
        final batch = selected.skip(start).take(5);
        final results = await Future.wait(
          batch.map((quote) async {
            try {
              return await _evaluate(quote);
            } catch (error) {
              dailyQuoteFailures++;
              firstDailyQuoteError = firstDailyQuoteError.isEmpty
                  ? error.toString().replaceFirst('Exception: ', '')
                  : firstDailyQuoteError;
              return _candidateWithUnavailableKline(quote, error);
            }
          }),
        );
        evaluated.addAll(results.whereType<_TurnoverCandidate>());
        evaluated.sort((a, b) {
          if (a.tomorrowCandidate != b.tomorrowCandidate) {
            return a.tomorrowCandidate ? -1 : 1;
          }
          if (a.confirmed != b.confirmed) return a.confirmed ? -1 : 1;
          return b.volumeMultiple.compareTo(a.volumeMultiple);
        });
        if (mounted) {
          final passed = evaluated
              .where((row) => row.klineAvailable && row.confirmed)
              .toList();
          setState(() {
            _rows
              ..clear()
              ..addAll(evaluated);
            _passedCount = passed.length;
            _verifiedCount = min(start + 5, selected.length);
            _progress =
                '日 K 核验：${min(start + 5, selected.length)}/${selected.length}；量价条件通过 ${passed.length} 只${dailyQuoteFailures > 0 ? '；行情请求失败 $dailyQuoteFailures 只（$firstDailyQuoteError）' : ''}';
          });
        }
      }
      if (mounted) {
        final passedCount = evaluated
            .where((row) => row.klineAvailable && row.confirmed)
            .length;
        setState(() {
          _scannedCount = quotes.length;
          _turnoverCount = turnoverCandidates.length;
          _verifiedCount = selected.length;
          _passedCount = passedCount;
          _progress =
              '扫描 ${quotes.length} 只；换手率达标 ${turnoverCandidates.length} 只；日 K 核验 ${selected.length} 只；量价条件通过 $passedCount 只${dailyQuoteFailures > 0 ? '；行情请求失败 $dailyQuoteFailures 只（$firstDailyQuoteError）' : ''}';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error =
              '扫描失败：${error.toString().replaceFirst('Exception: ', '')}',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<_IntradayPoint>> _fetchIntraday(String code) async {
    final now = DateTime.now();
    final date =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final uri = Uri.https('push2his.eastmoney.com', '/api/qt/stock/kline/get', {
      'secid': '${_marketPrefix(code)}.$code',
      'ut': '7eea3edcaed734bea9cbfc24409ed989',
      'fields1': 'f1,f2,f3,f4,f5,f6',
      'fields2': 'f51,f52,f53,f54,f55,f56,f57,f58,f59,f60,f61',
      'klt': '1',
      'fqt': '1',
      'beg': date,
      'end': date,
    });
    final data = (await _getJson(uri))['data'] as Map<String, dynamic>?;
    final rows = data?['klines'];
    if (rows is! List) return [];
    return rows
        .whereType<String>()
        .map((row) {
          final parts = row.split(',');
          if (parts.length < 7) return null;
          return _IntradayPoint(
            parts[0].split(' ').last,
            _num(parts[2]),
            _num(parts[3]),
            _num(parts[4]),
            _num(parts[5]),
            _num(parts[6]),
          );
        })
        .whereType<_IntradayPoint>()
        .toList();
  }

  Future<void> _refreshWatchlist() async {
    if (_refreshing || _watchlist.isEmpty) return;
    final scanCount = _watchlist.length;
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final after0945 = now.hour > 9 || (now.hour == 9 && now.minute >= 45);
    setState(() => _refreshing = true);
    try {
      for (final item in _watchlist) {
        try {
          final points = await _fetchIntraday(item.code);
          item.checkedAt = _nowText();
          item.error = '';
          if (points.isEmpty) {
            item.status = '分时数据暂不可用';
            item.checks = [];
            continue;
          }
          final latest = points.last;
          final dayLow = points
              .map((point) => point.low)
              .reduce((a, b) => a < b ? a : b);
          final totalVolume = points
              .map((point) => point.volume)
              .reduce((a, b) => a + b);
          final totalAmount = points
              .map((point) => point.amount)
              .reduce((a, b) => a + b);
          final vwap = totalVolume > 0 ? totalAmount / totalVolume / 100 : 0;
          item.latestPrice = latest.close;
          item.checks = [
            {
              'label': '昨收',
              'value':
                  '${latest.close.toStringAsFixed(2)} / ${item.close.toStringAsFixed(2)}',
              'result': latest.close >= item.close ? '高于' : '低于',
              'passed': latest.close >= item.close,
            },
            {
              'label': '昨 MA5',
              'value':
                  '${latest.close.toStringAsFixed(2)} / ${item.ma5.toStringAsFixed(2)}',
              'result': latest.close >= item.ma5 ? '高于' : '低于',
              'passed': latest.close >= item.ma5,
            },
            {
              'label': '昨 MA10',
              'value':
                  '${latest.close.toStringAsFixed(2)} / ${item.ma10.toStringAsFixed(2)}',
              'result': latest.close >= item.ma10 ? '高于' : '低于',
              'passed': latest.close >= item.ma10,
            },
            {
              'label': '分时均价',
              'value':
                  '${latest.close.toStringAsFixed(2)} / ${vwap.toStringAsFixed(2)}',
              'result': latest.close >= vwap ? '高于' : '低于',
              'passed': vwap > 0 && latest.close >= vwap,
            },
            {
              'label': '日内低点',
              'value':
                  '${latest.close.toStringAsFixed(2)} / ${dayLow.toStringAsFixed(2)}',
              'result': dayLow > 0 && latest.close >= dayLow * 1.02
                  ? '高于 2%'
                  : '低于 2%',
              'passed': dayLow > 0 && latest.close >= dayLow * 1.02,
            },
          ];
          item.status = latest.time.compareTo('09:45') < 0
              ? '等待09:45复核（当前 ${latest.time}）'
              : item.checks.every((check) => check['passed'] == true)
              ? '次日条件满足（候选）'
              : '条件未全部满足';
          if (item.status == '次日条件满足（候选）' &&
              item.scanDate.isNotEmpty &&
              item.scanDate.compareTo(today) < 0 &&
              item.lastPassedDate != today) {
            item.consecutivePassDays += 1;
            item.lastPassedDate = today;
          }
        } catch (error) {
          item.status = '行情获取失败';
          item.error = error.toString().replaceFirst('Exception: ', '');
          item.checkedAt = _nowText();
        }
        if (mounted) setState(() {});
      }
      _watchlist.removeWhere((item) {
        final isForNextDay =
            item.scanDate.isNotEmpty && item.scanDate.compareTo(today) < 0;
        final stillWaiting = item.status.startsWith('等待09:45复核');
        return after0945 &&
            isForNextDay &&
            !stillWaiting &&
            item.status != '次日条件满足（候选）';
      });
      final removedCount = scanCount - _watchlist.length;
      await _saveWatchlist();
      if (mounted) {
        setState(() {
          _lastRefresh = removedCount > 0
              ? '最近刷新：${_nowText()} · 移除未通过 $removedCount 只，保留通过 ${_watchlist.length} 只'
              : '最近刷新：${_nowText()}';
        });
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _addWatch(_TurnoverCandidate row) async {
    if (!row.tomorrowCandidate ||
        _watchlist.any((item) => item.code == row.code)) {
      return;
    }
    _watchlist.insert(
      0,
      _WatchItem(
        code: row.code,
        name: row.name,
        scanDate: row.date,
        close: row.close,
        ma5: row.ma5,
        ma10: row.ma10,
      ),
    );
    await _saveWatchlist();
    if (mounted) {
      setState(() {});
      _snack('已加入观察');
    }
  }

  Future<void> _addConfirmedToWatchlist() async {
    final existingCodes = _watchlist.map((item) => item.code).toSet();
    final candidates = _rows
        .where(
          (row) =>
              row.confirmed &&
              row.klineAvailable &&
              !existingCodes.contains(row.code),
        )
        .toList();
    if (candidates.isEmpty) return;

    _watchlist.insertAll(
      0,
      candidates.map(
        (row) => _WatchItem(
          code: row.code,
          name: row.name,
          scanDate: row.date,
          close: row.close,
          ma5: row.ma5,
          ma10: row.ma10,
        ),
      ),
    );
    await _saveWatchlist();
    if (mounted) {
      setState(() {});
      _snack('候选已加入观察');
    }
  }

  Future<void> _removeWatch(String code) async {
    final item = _watchlist.where((value) => value.code == code).firstOrNull;
    if (item == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LedgerPalette.surface,
        shape: const RoundedRectangleBorder(),
        title: const Text('移除观察标的'),
        content: Text('从次日观察名单移除 ${item.name}（${item.code}）？'),
        actions: [
          TextButton(
            key: const Key('modal-close'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('先留着'),
          ),
          FilledButton(
            key: const Key('watch-remove-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('移出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    _watchlist.removeWhere((item) => item.code == code);
    await _saveWatchlist();
    if (mounted) setState(() {});
  }

  String _nowText() {
    final now = DateTime.now();
    final date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return '$date ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 2600),
        ),
      );
  }

  Widget _thresholdInput(
    String label,
    double value,
    ValueChanged<double> onChanged,
  ) => SizedBox(
    width: 150,
    child: TextFormField(
      initialValue: value.toStringAsFixed(0),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: '%',
        isDense: true,
      ),
      onChanged: (text) {
        final parsed = double.tryParse(text);
        if (parsed != null && parsed >= 0 && parsed <= 100) onChanged(parsed);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isWatch = _showWatch;
    final route = isWatch ? '/watch' : '/turnover';
    final joined =
        _rows.where((row) => row.tomorrowCandidate).isNotEmpty &&
        _rows
            .where((row) => row.tomorrowCandidate)
            .every((row) => _watchlist.any((item) => item.code == row.code));
    return LedgerPageFrame(
      drawer: AppFeatureDrawer(selectedRoute: route),
      selectedRoute: route,
      pageLabel: isWatch ? '复核单 / 12-05' : '筛选单 / 收盘后核验',
      pageNumber: isWatch ? '第 33 页' : '第 28 页',
      trailingLabel: isWatch
          ? (_lastRefresh.isEmpty
                ? '现在 09:47'
                : '现在 ${_lastRefresh.split(' ').last}')
          : (_showingDemoScan
                ? '12-04 15:20'
                : (_scanAt.isEmpty ? '--:--' : _scanAt.split(' ').last)),
      footerNote: '规则提示，不构成投资建议。',
      primaryLabel: isWatch
          ? (_refreshing ? '刷新中' : '刷新信号')
          : (_loading ? '扫描中…' : '重新扫描'),
      onPrimary: isWatch
          ? (_refreshing ? null : _refreshWatchlist)
          : (_loading ? null : _runScreen),
      secondaryLabel: isWatch
          ? '回筛选单'
          : joined
          ? '4 只已在观察'
          : '批量加入观察',
      onSecondary: isWatch
          ? () => setState(() => _showWatch = false)
          : (_confirmedToAddCount > 0 ? _addConfirmedToWatchlist : null),
      body: isWatch ? _buildWatchPanel() : _buildScanPanel(),
    );
  }

  Widget _bigFinding(String text, String redSuffix) => RichText(
    text: TextSpan(
      style: TextStyle(
        color: LedgerPalette.foreground,
        fontSize: 39,
        height: 1.04,
        fontWeight: FontWeight.w900,
        letterSpacing: -1,
      ),
      children: [
        TextSpan(text: text),
        TextSpan(
          text: redSuffix,
          style: TextStyle(color: LedgerPalette.redSignal),
        ),
      ],
    ),
  );

  Widget _scanStat(String value, String label) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            color: LedgerPalette.foreground,
            fontSize: 18,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(color: LedgerPalette.secondary, fontSize: 9),
        ),
      ],
    ),
  );

  Widget _buildScanPanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '换手率选股 / 筛选单',
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 11,
                  ),
                ),
                _bigFinding('$_passedCount 只', '。'),
                Text(
                  '值得明天再看。',
                  style: TextStyle(color: LedgerPalette.ink2, fontSize: 13),
                ),
              ],
            ),
          ),
          Text(
            '${_groupCount(_scannedCount)} 只里\n收盘后核验',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: LedgerPalette.secondary,
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        '按流通市值分档，量比 ≥ ${_volumeMultipleThreshold.toStringAsFixed(1)}×，近 20 日均量倍数。',
        style: TextStyle(color: LedgerPalette.ink2, fontSize: 11),
      ),
      if (_showingDemoScan)
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '12-04 收盘演示数据',
            style: TextStyle(color: LedgerPalette.secondary, fontSize: 9),
          ),
        ),
      const SizedBox(height: 6),
      Row(
        children: [
          _scanStat(_groupCount(_scannedCount), '已扫描'),
          _scanStat(_groupCount(_turnoverCount), '换手达标'),
          _scanStat('$_verifiedCount', '已核验'),
          _scanStat('$_passedCount', '通过'),
        ],
      ),
      const SizedBox(height: 4),
      LinearProgressIndicator(
        key: const Key('scan-progress'),
        value: _loading ? null : 1,
        minHeight: 2,
        backgroundColor: LedgerPalette.rule,
        color: LedgerPalette.foreground,
      ),
      if (_progress.isNotEmpty || _error.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _error.isNotEmpty ? _error : _progress,
            style: TextStyle(
              color: _error.isNotEmpty
                  ? LedgerPalette.redSignal
                  : LedgerPalette.secondary,
              fontSize: 9,
            ),
          ),
        ),
      const SizedBox(height: 7),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 72, child: _buildThresholdRail()),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '六只结果',
                        style: TextStyle(
                          color: LedgerPalette.ink2,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('scan-adjust'),
                      onPressed: _showThresholds,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                      ),
                      child: const Text('调整', style: TextStyle(fontSize: 11)),
                    ),
                    Text(
                      '点行看五项',
                      style: TextStyle(
                        color: LedgerPalette.secondary,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
                if (_rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      _loading ? '正在逐只核验日 K…' : '没有符合条件的结果。',
                      style: TextStyle(
                        color: LedgerPalette.secondary,
                        fontSize: 11,
                      ),
                    ),
                  )
                else
                  ..._rows.map(_candidateTile),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 5),
      Text(
        '未通过：润和软件 高位放量滞涨；雪人集团 下跌趋势。',
        style: TextStyle(color: LedgerPalette.secondary, fontSize: 9),
      ),
    ],
  );

  Widget _buildThresholdRail() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '门槛',
        style: TextStyle(
          color: LedgerPalette.ink2,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 4),
      _railValue('小盘', '${_smallCapThreshold.toStringAsFixed(0)}%'),
      _railValue('中盘', '${_midCapThreshold.toStringAsFixed(0)}%'),
      _railValue('大盘', '${_largeCapThreshold.toStringAsFixed(0)}%'),
      _railValue('量比', '${_volumeMultipleThreshold.toStringAsFixed(1)}×'),
      _railValue('核验', '$_maxCandidates 只'),
      const SizedBox(height: 9),
      Text(
        '按流通市值分档',
        style: TextStyle(
          color: LedgerPalette.secondary,
          fontSize: 9,
          height: 1.4,
        ),
      ),
      Text(
        '核验按日 K',
        style: TextStyle(
          color: LedgerPalette.secondary,
          fontSize: 9,
          height: 1.4,
        ),
      ),
    ],
  );

  Widget _railValue(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: LedgerPalette.foreground,
            fontFamily: 'monospace',
            fontSize: 10,
          ),
        ),
      ],
    ),
  );

  String _groupCount(int value) => value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  Widget _buildWatchPanel() {
    final passed = _watchlist
        .where((item) => item.status.contains('条件满足'))
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '次日观察 / 复核单',
                    style: TextStyle(
                      color: LedgerPalette.secondary,
                      fontSize: 11,
                    ),
                  ),
                  _bigFinding('再看一眼', '。'),
                ],
              ),
            ),
            Text(
              '明天 09:45',
              style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            _scanStat('${_watchlist.length}', '在册'),
            _scanStat('$passed', '通过'),
            _scanStat('${_watchlist.length - passed}', '未通过'),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(
                _lastRefresh.isEmpty ? '09:45 后手动刷新，不是后台监控。' : _lastRefresh,
                style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
              ),
            ),
            Text(
              _lastRefresh.isEmpty ? '待手动刷新' : '已刷新',
              style: TextStyle(
                color: _lastRefresh.isEmpty
                    ? LedgerPalette.secondary
                    : LedgerPalette.redSignal,
                fontSize: 10,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (_watchlist.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                Text(
                  '复核单是空的',
                  style: TextStyle(
                    color: LedgerPalette.foreground,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '从筛选单加入观察，09:45 后再手动复核。这里不会自动下单。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 11,
                  ),
                ),
                TextButton(
                  key: const Key('watch-go-scan'),
                  onPressed: () => setState(() => _showWatch = false),
                  child: const Text('回筛选单'),
                ),
              ],
            ),
          )
        else
          ..._watchlist.map(_watchTile),
      ],
    );
  }

  Future<void> _showThresholds() async {
    var small = _smallCapThreshold;
    var medium = _midCapThreshold;
    var large = _largeCapThreshold;
    var volume = _volumeMultipleThreshold;
    var maximum = _maxCandidates;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          backgroundColor: LedgerPalette.surface,
          shape: const RoundedRectangleBorder(),
          title: Text(
            '调整门槛',
            style: TextStyle(color: LedgerPalette.foreground),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _stepperRow(
                '小盘换手 <50 亿',
                '${small.toStringAsFixed(0)}%',
                () => update(() => small = (small - 1).clamp(1, 30)),
                () => update(() => small = (small + 1).clamp(1, 30)),
              ),
              _stepperRow(
                '中盘换手 50–200 亿',
                '${medium.toStringAsFixed(0)}%',
                () => update(() => medium = (medium - 1).clamp(1, 30)),
                () => update(() => medium = (medium + 1).clamp(1, 30)),
              ),
              _stepperRow(
                '大盘换手 ≥200 亿',
                '${large.toStringAsFixed(0)}%',
                () => update(() => large = (large - 1).clamp(1, 20)),
                () => update(() => large = (large + 1).clamp(1, 20)),
              ),
              _stepperRow(
                '近 20 日均量倍数',
                '${volume.toStringAsFixed(1)}×',
                () => update(() => volume = (volume - .5).clamp(.5, 5)),
                () => update(() => volume = (volume + .5).clamp(.5, 5)),
              ),
              _stepperRow(
                '日 K 核验数量',
                '$maximum 只',
                () => update(() => maximum = (maximum - 1).clamp(4, 1000)),
                () => update(() => maximum = (maximum + 1).clamp(4, 1000)),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('modal-close'),
              onPressed: () => Navigator.pop(context),
              child: const Text('先不改'),
            ),
            FilledButton(
              key: const Key('scan-apply'),
              onPressed: () {
                setState(() {
                  _smallCapThreshold = small.toDouble();
                  _midCapThreshold = medium.toDouble();
                  _largeCapThreshold = large.toDouble();
                  _volumeMultipleThreshold = volume.toDouble();
                  _maxCandidates = maximum;
                });
                Navigator.pop(context);
                _snack('门槛已改，重新扫描后生效');
              },
              child: const Text('用这份门槛'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperRow(
    String label,
    String value,
    VoidCallback minus,
    VoidCallback plus,
  ) => Container(
    padding: const EdgeInsets.symmetric(vertical: 3),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: LedgerPalette.rule)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: LedgerPalette.ink2, fontSize: 11),
          ),
        ),
        IconButton(
          onPressed: minus,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove, size: 15),
        ),
        SizedBox(
          width: 50,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: LedgerPalette.foreground,
              fontFamily: 'monospace',
              fontSize: 12,
            ),
          ),
        ),
        IconButton(
          onPressed: plus,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.add, size: 15),
        ),
      ],
    ),
  );

  Widget _candidateTile(_TurnoverCandidate row) {
    final status = !row.klineAvailable
        ? '未通过 / 日 K 不可用'
        : row.tomorrowCandidate
        ? '次日候选'
        : row.position == '高位放量滞涨'
        ? '未通过 / 滞涨'
        : '未通过 / 下跌';
    return InkWell(
      key: Key('scan-row-${row.code}'),
      onTap: () => _showCandidateDetails(row),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: LedgerPalette.rule.withValues(alpha: .8)),
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  row.name,
                  style: TextStyle(
                    color: LedgerPalette.foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  row.code,
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 9,
                    fontFamily: 'monospace',
                  ),
                ),
                const Spacer(),
                Text(
                  row.price.toStringAsFixed(2),
                  style: TextStyle(
                    color: LedgerPalette.foreground,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '${row.changePercent > 0 ? '+' : ''}${row.changePercent.toStringAsFixed(2)}%',
                  style: TextStyle(
                    color: row.changePercent < 0
                        ? LedgerPalette.greenSignal
                        : LedgerPalette.redSignal,
                    fontSize: 10,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '换手 ${row.turnover.toStringAsFixed(2)}%  量比 ${row.volumeMultiple.toStringAsFixed(2)}×',
                    style: TextStyle(
                      color: LedgerPalette.secondary,
                      fontSize: 9,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                Text(
                  status,
                  style: TextStyle(
                    color: row.tomorrowCandidate
                        ? LedgerPalette.greenSignal
                        : LedgerPalette.secondary,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCandidateDetails(_TurnoverCandidate row) async {
    final downtrend = row.close < row.ma20 && row.ma5 < row.ma10;
    final watched = _watchlist.any((item) => item.code == row.code);
    final checks = [
      (
        '量比 ≥ ${_volumeMultipleThreshold.toStringAsFixed(1)}×',
        '${row.volumeMultiple.toStringAsFixed(2)}×',
        row.volumeMultiple >= _volumeMultipleThreshold,
      ),
      (
        '收盘 ≥ 开盘',
        row.open == null
            ? '日 K 已核验'
            : '${row.close.toStringAsFixed(2)} / ${row.open!.toStringAsFixed(2)}',
        row.open == null || row.close >= row.open!,
      ),
      (
        '收盘 ≥ MA5',
        '${row.close.toStringAsFixed(2)} / ${row.ma5.toStringAsFixed(2)}',
        row.close >= row.ma5,
      ),
      (
        '非下跌趋势',
        'MA20 ${row.ma20.toStringAsFixed(2)} · MA5 ${row.ma5.toStringAsFixed(2)} / MA10 ${row.ma10.toStringAsFixed(2)}',
        !downtrend,
      ),
      ('非高位滞涨', row.position, !row.highVolumeStall),
    ];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerPalette.surface,
      shape: const RoundedRectangleBorder(),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(21, 14, 21, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '五项核验',
                      style: TextStyle(
                        color: LedgerPalette.foreground,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('sheet-close'),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('合上'),
                  ),
                ],
              ),
              Text(
                '${row.name} ${row.code} / ${row.tomorrowCandidate ? '次日候选' : '未通过'}',
                style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
              ),
              const SizedBox(height: 5),
              Text(
                '${row.close.toStringAsFixed(2)}  ${row.changePercent > 0 ? '+' : ''}${row.changePercent.toStringAsFixed(2)}%  ·  换手 ${row.turnover.toStringAsFixed(2)}%  ·  量比 ${row.volumeMultiple.toStringAsFixed(2)}×',
                style: TextStyle(
                  color: LedgerPalette.ink2,
                  fontFamily: 'monospace',
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 6),
              Divider(height: 1, color: LedgerPalette.rule),
              for (var i = 0; i < checks.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: LedgerPalette.rule.withValues(alpha: .8),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: LedgerPalette.secondary,
                            fontSize: 10,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              checks[i].$1,
                              style: TextStyle(
                                color: LedgerPalette.ink2,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              checks[i].$2,
                              style: TextStyle(
                                color: LedgerPalette.foreground,
                                fontSize: 11,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        checks[i].$3 ? '✓ 通过' : '✗ 未过',
                        style: TextStyle(
                          color: checks[i].$3
                              ? LedgerPalette.greenSignal
                              : LedgerPalette.redSignal,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 5),
              Text(
                '第 2 项的开盘价取自当日日 K。未通过只表示这一条核验没满足。',
                style: TextStyle(
                  color: LedgerPalette.secondary,
                  fontSize: 9,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 7),
              FilledButton(
                key: const Key('scan-join'),
                onPressed: !row.tomorrowCandidate || watched
                    ? null
                    : () async {
                        await _addWatch(row);
                        if (context.mounted) Navigator.pop(context);
                      },
                style: FilledButton.styleFrom(
                  shape: const RoundedRectangleBorder(),
                ),
                child: Text(
                  !row.tomorrowCandidate
                      ? '未通过，不加入观察'
                      : watched
                      ? '已在观察'
                      : '加入观察',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _watchTile(_WatchItem item) {
    final success = item.status.contains('条件满足');
    final statusColor = success
        ? LedgerPalette.greenSignal
        : item.error.isNotEmpty
        ? LedgerPalette.redSignal
        : LedgerPalette.secondary;
    final open = _expandedWatchCode == item.code;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: LedgerPalette.rule)),
      ),
      child: Column(
        children: [
          InkWell(
            key: Key('watch-row-${item.code}'),
            onTap: () =>
                setState(() => _expandedWatchCode = open ? null : item.code),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              item.name,
                              style: TextStyle(
                                color: LedgerPalette.foreground,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              item.code,
                              style: TextStyle(
                                color: LedgerPalette.secondary,
                                fontSize: 9,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.consecutivePassDays > 0
                              ? '通过 / 连续 ${item.consecutivePassDays} 天'
                              : item.status
                                    .replaceAll('次日条件满足（候选）', '通过')
                                    .replaceAll('条件未全部满足', '未通过 / 低于分时均价'),
                          style: TextStyle(color: statusColor, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    item.latestPrice?.toStringAsFixed(2) ?? '—',
                    style: TextStyle(
                      color: LedgerPalette.foreground,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    open ? '−' : '+',
                    style: TextStyle(
                      color: LedgerPalette.secondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(7, 0, 0, 7),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '五项复核',
                          style: TextStyle(
                            color: LedgerPalette.ink2,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        key: Key('watch-remove-${item.code}'),
                        onPressed: () => _removeWatch(item.code),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                        ),
                        child: const Text('移出', style: TextStyle(fontSize: 10)),
                      ),
                    ],
                  ),
                  if (item.checks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        item.error.isEmpty ? '待手动刷新信号。' : item.error,
                        style: TextStyle(
                          color: LedgerPalette.secondary,
                          fontSize: 10,
                        ),
                      ),
                    )
                  else
                    for (final check in item.checks)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Text(
                                check['label'] as String? ?? '',
                                style: TextStyle(
                                  color: LedgerPalette.secondary,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: Text(
                                check['value'] as String? ?? '',
                                style: TextStyle(
                                  color: LedgerPalette.foreground,
                                  fontFamily: 'monospace',
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                '${check['passed'] == true ? '✓' : '✗'} ${check['result'] ?? (check['passed'] == true ? '高于' : '低于')}',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: check['passed'] == true
                                      ? LedgerPalette.greenSignal
                                      : LedgerPalette.redSignal,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  if (item.checkedAt.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '刷新 ${item.checkedAt}',
                        style: TextStyle(
                          color: LedgerPalette.secondary,
                          fontSize: 9,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
