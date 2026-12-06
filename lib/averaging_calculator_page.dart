import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'feature_drawer.dart';
import 'ledger_widgets.dart';

class AveragingCalculatorPage extends StatefulWidget {
  const AveragingCalculatorPage({super.key});

  @override
  State<AveragingCalculatorPage> createState() =>
      _AveragingCalculatorPageState();
}

class _AveragingCalculatorPageState extends State<AveragingCalculatorPage> {
  final _costPriceController = TextEditingController();
  final _holdingSharesController = TextEditingController();
  final _addPriceController = TextEditingController();
  final _addSharesController = TextEditingController();
  final _commissionController = TextEditingController();
  final _transferFeeController = TextEditingController();
  final _communicationFeeController = TextEditingController();

  double? _readNumber(TextEditingController controller) =>
      double.tryParse(controller.text.trim());

  @override
  void initState() {
    super.initState();
    _costPriceController.text = '16.38';
    _holdingSharesController.text = '2200';
    _addPriceController.text = '14.90';
    _addSharesController.text = '1000';
    _commissionController.text = '5.00';
    _transferFeeController.text = '0.20';
    _communicationFeeController.text = '1.00';
  }

  int? _readShares(TextEditingController controller) =>
      int.tryParse(controller.text.trim());

  double? _optionalFee(TextEditingController controller) {
    if (controller.text.trim().isEmpty) return 0;
    final fee = _readNumber(controller);
    return fee != null && fee >= 0 ? fee : null;
  }

  int? get _finalShares {
    final holdings = _readShares(_holdingSharesController);
    final added = _readShares(_addSharesController);
    if (holdings == null || added == null || holdings <= 0 || added <= 0) {
      return null;
    }
    return holdings.round() + added.round();
  }

  double? get _totalCost {
    final costPrice = _readNumber(_costPriceController);
    final holdings = _readShares(_holdingSharesController);
    final addPrice = _readNumber(_addPriceController);
    final added = _readShares(_addSharesController);
    if (costPrice == null ||
        holdings == null ||
        addPrice == null ||
        added == null ||
        costPrice <= 0 ||
        holdings <= 0 ||
        addPrice <= 0 ||
        added <= 0) {
      return null;
    }
    final fees = [
      _commissionController,
      _transferFeeController,
      _communicationFeeController,
    ].map(_optionalFee).toList();
    if (fees.any((fee) => fee == null)) return null;
    final totalFees = fees.cast<double>().fold<double>(
      0,
      (sum, fee) => sum + fee,
    );
    return costPrice * holdings + addPrice * added + totalFees;
  }

  double? get _averageCost {
    final shares = _finalShares;
    final total = _totalCost;
    if (shares == null || shares == 0 || total == null) return null;
    return total / shares;
  }

  @override
  void dispose() {
    _costPriceController.dispose();
    _holdingSharesController.dispose();
    _addPriceController.dispose();
    _addSharesController.dispose();
    _commissionController.dispose();
    _transferFeeController.dispose();
    _communicationFeeController.dispose();
    super.dispose();
  }

  Widget _input(
    String label,
    TextEditingController controller, {
    String suffix = '',
    bool integer = false,
  }) => TextField(
    controller: controller,
    keyboardType: TextInputType.numberWithOptions(decimal: !integer),
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix.isEmpty ? null : suffix,
      isDense: true,
      filled: false,
      border: UnderlineInputBorder(
        borderSide: BorderSide(
          color: appIsNight ? Colors.white24 : Colors.black26,
        ),
      ),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(
          color: appIsNight ? Colors.white24 : Colors.black26,
        ),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: AppPalette.accent, width: 1.5),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final finalShares = _finalShares;
    final total = _totalCost;
    final average = _averageCost;
    final cost = _readNumber(_costPriceController);
    final reduction = cost == null || average == null ? null : cost - average;
    final reductionPercent = reduction == null || cost == null || cost == 0
        ? null
        : reduction / cost * 100;

    return LedgerPageFrame(
      drawer: const AppFeatureDrawer(selectedRoute: '/averaging'),
      selectedRoute: '/averaging',
      pageLabel: '稿纸 / 不写入持仓账户',
      pageNumber: '第 41 页',
      trailingLabel: '本地测算',
      footerNote: '仅作测算，不写入持仓；不构成投资建议。',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '补仓计算',
                style: TextStyle(
                  color: LedgerPalette.foreground,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '数字可改，实时重算',
                style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _ledgerField('原成本价', _costPriceController, '元', 'calc-cost'),
          _ledgerField(
            '原持股',
            _holdingSharesController,
            '股',
            'calc-shares',
            integer: true,
          ),
          _ledgerField('补仓价', _addPriceController, '元', 'calc-addprice'),
          _ledgerField(
            '补仓股数',
            _addSharesController,
            '股',
            'calc-addshares',
            integer: true,
          ),
          const SizedBox(height: 7),
          Divider(height: 1, color: LedgerPalette.rule),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 3),
            child: Row(
              children: [
                Text(
                  '费用',
                  style: TextStyle(color: LedgerPalette.ink2, fontSize: 12),
                ),
                const Spacer(),
                Text(
                  '留空按 0',
                  style: TextStyle(
                    color: LedgerPalette.secondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _feeInput('手续费', _commissionController, 'calc-fee0'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _feeInput('过户费', _transferFeeController, 'calc-fee1'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _feeInput(
                  '通信费',
                  _communicationFeeController,
                  'calc-fee2',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: LedgerPalette.rule),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              '竖式',
              style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
            ),
          ),
          _equationLine(
            '${_costPriceController.text} × ${_group(_holdingSharesController.text)}',
            total == null
                ? '—'
                : _groupValue(
                    (_readNumber(_costPriceController) ?? 0) *
                        (_readShares(_holdingSharesController) ?? 0),
                    2,
                  ),
          ),
          _equationLine(
            '${_addPriceController.text} × ${_group(_addSharesController.text)}',
            total == null
                ? '—'
                : '+ ${_groupValue((_readNumber(_addPriceController) ?? 0) * (_readShares(_addSharesController) ?? 0), 2)}',
          ),
          _equationLine(
            '费用合计',
            _totalFees == null ? '—' : '+ ${_groupValue(_totalFees!, 2)}',
          ),
          Divider(height: 8, color: LedgerPalette.rule),
          _equationLine(
            '新总成本',
            total == null ? '—' : _groupValue(total, 2),
            strong: true,
          ),
          _equationLine(
            '÷ ${finalShares == null ? '—' : _group(finalShares.toString())}',
            average == null ? '—' : average.toStringAsFixed(4),
          ),
          const SizedBox(height: 5),
          Divider(height: 1, color: LedgerPalette.rule),
          const SizedBox(height: 5),
          Text(
            '新单位成本',
            style: TextStyle(color: LedgerPalette.secondary, fontSize: 11),
          ),
          Text(
            average == null ? '—' : average.toStringAsFixed(4),
            key: const Key('calc-unit'),
            style: TextStyle(
              color: LedgerPalette.foreground,
              fontFamily: 'monospace',
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            average == null
                ? '(费用留空按 0；无效数值不给有效结果)'
                : '(${_costPriceController.text} × ${_group(_holdingSharesController.text)} + ${_addPriceController.text} × ${_group(_addSharesController.text)} + ${_groupValue(_totalFees ?? 0, 2)}) ÷ ${_group(finalShares.toString())} = ${average.toStringAsFixed(4)}',
            style: TextStyle(
              color: LedgerPalette.secondary,
              fontFamily: 'monospace',
              fontSize: 9,
              height: 1.4,
            ),
          ),
          Divider(height: 9, color: LedgerPalette.rule),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '新单位成本',
                      style: TextStyle(
                        color: LedgerPalette.secondary,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      average == null ? '—' : average.toStringAsFixed(2),
                      style: TextStyle(
                        color: LedgerPalette.foreground,
                        fontSize: 39,
                        height: 1.03,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Container(
                      width: 110,
                      height: 2,
                      color: LedgerPalette.redSignal,
                    ),
                  ],
                ),
              ),
              if (average != null && cost != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '原 ${cost.toStringAsFixed(2)}，降至 ${average.toStringAsFixed(2)}',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: LedgerPalette.ink2,
                            fontSize: 10,
                          ),
                        ),
                        Text(
                          '${reduction! >= 0 ? '降' : '升'} ${reduction.abs().toStringAsFixed(2)} 元 / ${reductionPercent!.abs().toStringAsFixed(1)}%',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: LedgerPalette.greenSignal,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: _result(
                  '新总股数',
                  finalShares == null ? '—' : _group(finalShares.toString()),
                ),
              ),
              Expanded(
                child: _result(
                  '新总成本',
                  total == null ? '—' : _groupValue(total, 2),
                ),
              ),
              OutlinedButton(
                key: const Key('calc-reset'),
                onPressed: _reset,
                style: OutlinedButton.styleFrom(
                  shape: const RoundedRectangleBorder(),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                ),
                child: const Text('重置', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          if (average == null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '原成本、股数、补仓价与股数都要是正数；股数为整数。费用可以留空，按 0 计。',
                style: TextStyle(color: LedgerPalette.redSignal, fontSize: 10),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ledgerField(
    String label,
    TextEditingController controller,
    String suffix,
    String key, {
    bool integer = false,
  }) => Container(
    height: 34,
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: LedgerPalette.rule)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: LedgerPalette.secondary, fontSize: 12),
          ),
        ),
        SizedBox(
          width: 110,
          child: TextField(
            key: Key(key),
            controller: controller,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.numberWithOptions(decimal: !integer),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp(integer ? r'[0-9]' : r'[0-9.]'),
              ),
            ],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              suffixText: suffix,
              filled: false,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 5),
            ),
            style: TextStyle(
              color: LedgerPalette.foreground,
              fontFamily: 'monospace',
              fontSize: 14,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _feeInput(
    String label,
    TextEditingController controller,
    String key,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
      ),
      TextField(
        key: Key(key),
        controller: controller,
        textAlign: TextAlign.right,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          isDense: true,
          suffixText: '元',
          filled: false,
          border: UnderlineInputBorder(
            borderSide: BorderSide(color: LedgerPalette.rule),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
        ),
        style: TextStyle(
          color: LedgerPalette.foreground,
          fontFamily: 'monospace',
          fontSize: 12,
        ),
      ),
    ],
  );

  Widget _equationLine(String label, String value, {bool strong = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: LedgerPalette.secondary,
                  fontSize: 10,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            Text(
              '=',
              style: TextStyle(color: LedgerPalette.secondary, fontSize: 10),
            ),
            const SizedBox(width: 18),
            Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: LedgerPalette.foreground,
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: strong ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ],
        ),
      );

  String _group(String value) =>
      value.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  String _groupValue(double value, int decimals) {
    final fixed = value.abs().toStringAsFixed(decimals).split('.');
    return '${value < 0 ? '−' : ''}${_group(fixed.first)}${fixed.length > 1 ? '.${fixed.last}' : ''}';
  }

  double? get _totalFees {
    final fees = [
      _commissionController,
      _transferFeeController,
      _communicationFeeController,
    ].map(_optionalFee).toList();
    if (fees.any((fee) => fee == null)) return null;
    return fees.cast<double>().fold<double>(0, (a, b) => a + b);
  }

  Widget _sectionTitle(String title, {String? trailing}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Text(
          title,
          style: TextStyle(
            color: appIsNight ? AppPalette.darkMuted : AppPalette.lightMuted,
            fontSize: 12,
          ),
        ),
        const Spacer(),
        if (trailing != null)
          Text(
            trailing,
            style: TextStyle(
              color: appIsNight ? AppPalette.darkMuted : AppPalette.lightMuted,
              fontSize: 12,
            ),
          ),
      ],
    ),
  );

  void _reset() {
    _costPriceController.text = '16.38';
    _holdingSharesController.text = '2200';
    _addPriceController.text = '14.90';
    _addSharesController.text = '1000';
    _commissionController.text = '5.00';
    _transferFeeController.text = '0.20';
    _communicationFeeController.text = '1.00';
    setState(() {});
  }

  Widget _result(String label, String value, {bool emphasize = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        label,
        style: TextStyle(
          color: appIsNight ? AppPalette.darkMuted : const Color(0xFF536275),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          color: AppPalette.accent,
          fontSize: emphasize ? 20 : 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}
