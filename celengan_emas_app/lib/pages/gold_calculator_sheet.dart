import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'common.dart';

/// Hasil pilihan dari Kalkulator Emas untuk diteruskan ke form catat aset.
class GoldCalculatorResult {
  const GoldCalculatorResult({
    required this.weight,
    required this.purchasePrice,
  });

  final double weight;
  final double purchasePrice;
}

/// Menampilkan BottomSheet Kalkulator Emas interaktif 2-arah + proyeksi investasi.
Future<GoldCalculatorResult?> showGoldCalculatorSheet(
  BuildContext context, {
  required int buyPricePerGram,
  required int buybackPricePerGram,
}) {
  return showModalBottomSheet<GoldCalculatorResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: CeColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _GoldCalculatorSheet(
      buyPricePerGram: buyPricePerGram,
      buybackPricePerGram: buybackPricePerGram,
    ),
  );
}

enum _CalculatorMode { gram, budget }

class _GoldCalculatorSheet extends StatefulWidget {
  const _GoldCalculatorSheet({
    required this.buyPricePerGram,
    required this.buybackPricePerGram,
  });

  final int buyPricePerGram;
  final int buybackPricePerGram;

  @override
  State<_GoldCalculatorSheet> createState() => _GoldCalculatorSheetState();
}

class _GoldCalculatorSheetState extends State<_GoldCalculatorSheet> {
  static const List<double> _quickGrams = <double>[1, 5, 10, 25, 50, 100];
  static const List<int> _quickBudgets = <int>[
    500000,
    1000000,
    5000000,
    10000000,
  ];
  static const List<double> _growthPresets = <double>[5, 10, 15];

  _CalculatorMode _mode = _CalculatorMode.gram;
  final TextEditingController _gramController = TextEditingController(text: '10');
  final TextEditingController _budgetController =
      TextEditingController(text: '5.000.000');

  double _annualGrowthPercent = 10;

  @override
  void dispose() {
    _gramController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  double get _parsedGram =>
      double.tryParse(_gramController.text.trim().replaceAll(',', '.')) ?? 0.0;

  double get _parsedBudget {
    final digits = _budgetController.text.replaceAll(RegExp(r'\D'), '');
    return double.tryParse(digits) ?? 0.0;
  }

  double get _effectiveGram {
    if (_mode == _CalculatorMode.gram) {
      return _parsedGram;
    }
    if (widget.buyPricePerGram <= 0) return 0.0;
    return _parsedBudget / widget.buyPricePerGram;
  }

  double get _totalBuyPrice {
    if (_mode == _CalculatorMode.budget) {
      return _parsedBudget;
    }
    return _parsedGram * widget.buyPricePerGram;
  }

  double get _totalBuybackValue => _effectiveGram * widget.buybackPricePerGram;

  double get _spreadAmount => math.max(0, _totalBuyPrice - _totalBuybackValue);

  String _formatFourDecimals(double value) {
    if (value <= 0) return '0';
    return value
        .toStringAsFixed(4)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '')
        .replaceAll('.', ',');
  }

  String _formatCompactBudgetLabel(int amount) {
    if (amount >= 1000000) {
      final jt = amount ~/ 1000000;
      return 'Rp ${jt}jt';
    }
    final rb = amount ~/ 1000;
    return 'Rp ${rb}rb';
  }

  void _selectQuickGram(double gram) {
    final text = gram == gram.roundToDouble()
        ? gram.toInt().toString()
        : gram.toString();
    _gramController.text = text;
    _gramController.selection = TextSelection.collapsed(offset: text.length);
    setState(() {});
  }

  void _selectQuickBudget(int amount) {
    final formatted = _ThousandsSeparatorFormatter.formatDigits(amount.toString());
    _budgetController.text = formatted;
    _budgetController.selection =
        TextSelection.collapsed(offset: formatted.length);
    setState(() {});
  }

  void _handleRecordAsset() {
    final gram = double.parse(_effectiveGram.toStringAsFixed(2));
    final price = _totalBuyPrice.roundToDouble();
    if (gram <= 0 || price <= 0) {
      return;
    }
    Navigator.of(context).pop(
      GoldCalculatorResult(weight: gram, purchasePrice: price),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final canRecord = _effectiveGram > 0 && _totalBuyPrice > 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: CeColors.cardHigh,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: CeColors.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.calculate_outlined,
                    color: CeColors.gold,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kalkulator Emas',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: CeColors.text,
                        ),
                      ),
                      Text(
                        'Simulasi beli, buyback & proyeksi investasi',
                        style: TextStyle(
                          fontSize: 11,
                          color: CeColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: CeColors.textMuted, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Acuan harga hari ini
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Harga Beli 24K/g',
                        style: TextStyle(fontSize: 10, color: CeColors.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiah(widget.buyPricePerGram),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: CeColors.gold,
                        ),
                      ),
                    ],
                  ),
                  Container(width: 1, height: 28, color: CeColors.cardHigh),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Harga Buyback/g',
                        style: TextStyle(fontSize: 10, color: CeColors.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatRupiah(widget.buybackPricePerGram),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: CeColors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Mode Switcher (2 Arah)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  _buildModeTab(_CalculatorMode.gram, 'Berat Gram'),
                  _buildModeTab(_CalculatorMode.budget, 'Budget Rupiah'),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_mode == _CalculatorMode.gram)
              _buildGramInputSection()
            else
              _buildBudgetInputSection(),

            const SizedBox(height: 14),

            // Hasil Kalkulasi Real-Time
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: CeColors.gold.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'HASIL SIMULASI',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: CeColors.gold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_mode == _CalculatorMode.gram) ...[
                    _ResultRow(
                      label: 'Estimasi Harga Beli',
                      value: formatRupiah(_totalBuyPrice),
                      valueColor: CeColors.text,
                      isBold: true,
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Estimasi Nilai Buyback',
                      value: formatRupiah(_totalBuybackValue),
                      valueColor: CeColors.green,
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Selisih Spread / Margin',
                      value: formatRupiah(_spreadAmount),
                      valueColor: CeColors.red,
                    ),
                  ] else ...[
                    _ResultRow(
                      label: 'Estimasi Emas Didapat',
                      value: '${_formatFourDecimals(_effectiveGram)} gr',
                      valueColor: CeColors.gold,
                      isBold: true,
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Nilai Buyback Langsung',
                      value: formatRupiah(_totalBuybackValue),
                      valueColor: CeColors.green,
                    ),
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Selisih Spread / Margin',
                      value: formatRupiah(_spreadAmount),
                      valueColor: CeColors.red,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Simulasi Proyeksi Masa Depan
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'PROYEKSI INVESTASI',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: CeColors.text,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        '+${_annualGrowthPercent.round()}% / tahun',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: CeColors.gold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final preset in _growthPresets) ...[
                        CeChip(
                          label: '+${preset.toInt()}%',
                          selected: _annualGrowthPercent == preset,
                          onTap: () =>
                              setState(() => _annualGrowthPercent = preset),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: CeColors.gold,
                      inactiveTrackColor: CeColors.cardHigh,
                      thumbColor: CeColors.gold,
                      overlayColor: CeColors.gold.withValues(alpha: 0.2),
                    ),
                    child: Slider(
                      value: _annualGrowthPercent,
                      min: 1,
                      max: 25,
                      divisions: 24,
                      onChanged: (val) =>
                          setState(() => _annualGrowthPercent = val),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: _buildProjectionCard(1)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildProjectionCard(3)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildProjectionCard(5)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Tombol Aksi
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: CeColors.textMuted,
                        side: const BorderSide(color: CeColors.cardHigh),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Tutup'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: canRecord ? _handleRecordAsset : null,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text(
                        'Catat Aset',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CeColors.gold,
                        foregroundColor: CeColors.goldDark,
                        disabledBackgroundColor: CeColors.cardHigh,
                        disabledForegroundColor: CeColors.textMuted,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeTab(_CalculatorMode mode, String label) {
    final selected = _mode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _mode = mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? CeColors.cardHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              color: selected ? CeColors.gold : CeColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGramInputSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Jumlah Berat Emas (Gram)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: CeColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _gramController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d{0,4}')),
          ],
          onChanged: (_) => setState(() {}),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: CeColors.text,
          ),
          decoration: InputDecoration(
            suffixText: 'gr',
            suffixStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: CeColors.gold,
            ),
            hintText: 'Contoh: 10',
            hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
            filled: true,
            fillColor: CeColors.cardDeep,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: CeColors.gold, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final gram in _quickGrams)
              CeChip(
                label: '${formatGram(gram)}g',
                selected: _parsedGram == gram,
                onTap: () => _selectQuickGram(gram),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildBudgetInputSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Nominal Investasi (Rupiah)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: CeColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _budgetController,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            _ThousandsSeparatorFormatter(),
          ],
          onChanged: (_) => setState(() {}),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: CeColors.text,
          ),
          decoration: InputDecoration(
            prefixText: 'Rp ',
            prefixStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: CeColors.gold,
            ),
            hintText: 'Contoh: 5.000.000',
            hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
            filled: true,
            fillColor: CeColors.cardDeep,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: CeColors.gold, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final budget in _quickBudgets)
              CeChip(
                label: _formatCompactBudgetLabel(budget),
                selected: _parsedBudget.round() == budget,
                onTap: () => _selectQuickBudget(budget),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildProjectionCard(int years) {
    final baseValue = _totalBuyPrice;
    final rate = _annualGrowthPercent / 100;
    final projected = baseValue * math.pow(1 + rate, years);
    final gain = math.max(0, projected - baseValue);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: CeColors.card,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$years Tahun',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: CeColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatCompactRupiah(projected),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: CeColors.text,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '+${_formatCompactRupiah(gain)}',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: CeColors.green,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  String _formatCompactRupiah(num value) {
    if (value >= 1000000000) {
      final m = (value / 1000000000)
          .toStringAsFixed(2)
          .replaceAll('.', ',')
          .replaceAll(RegExp(r',?0+$'), '');
      return 'Rp $m M';
    }
    if (value >= 1000000) {
      final jt = (value / 1000000)
          .toStringAsFixed(2)
          .replaceAll('.', ',')
          .replaceAll(RegExp(r',?0+$'), '');
      return 'Rp $jt Jt';
    }
    return formatRupiah(value);
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: CeColors.textMuted),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14 : 12,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _ThousandsSeparatorFormatter extends TextInputFormatter {
  static String formatDigits(String digits) {
    if (digits.isEmpty) return '';
    return digits.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final formatted = formatDigits(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
