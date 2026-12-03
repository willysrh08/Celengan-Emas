import 'package:flutter/material.dart';

import '../models/gold_asset.dart';
import '../models/gold_market_price.dart';
import '../services/api_service.dart';
import '../services/market_price_repository.dart';
import 'common.dart';

/// Tab "Harga Pasar": harga emas hari ini, grafik, harga per kadar, dan simulasi.
class HargaPasarPage extends StatefulWidget {
  const HargaPasarPage({super.key, this.initialMarketPrice});

  final GoldMarketPrice? initialMarketPrice;

  @override
  State<HargaPasarPage> createState() => _HargaPasarPageState();
}

class _HargaPasarPageState extends State<HargaPasarPage> {
  static const _ranges = <String>['1M', '1B', '3B', '6B', '1T'];
  final MarketPriceRepository _repository = const MarketPriceRepository();

  String _range = '1B';
  final _gramController = TextEditingController(text: '10');
  int _karat = 24;

  GoldMarketPrice? _marketPrice;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _marketPrice = widget.initialMarketPrice;
    _loadMarketPrice(_range);
  }

  Future<void> _loadMarketPrice(String range) async {
    setState(() {
      _range = range;
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await _repository.fetchMarketPrice(range: range);
      if (!mounted) {
        return;
      }
      setState(() {
        _marketPrice = result;
        _isLoading = false;
      });
    } on ApiException catch (exception) {
      if (mounted) {
        setState(() {
          _errorMessage = exception.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat data harga pasar emas.';
          _isLoading = false;
        });
      }
    }
  }

  String _subtitleText() {
    final raw = _marketPrice?.updatedAt;
    if (raw == null || raw.isEmpty) {
      return 'Harga pasar emas 24K terkini';
    }
    final datePart = raw.split('T').first;
    return 'Diperbarui ${formatIndonesianDate(datePart)}';
  }

  @override
  void dispose() {
    _gramController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final price24k = _marketPrice?.pricePerGram24k ?? kGoldPricePerGram;
    final buyback = _marketPrice?.buybackPrice ?? (price24k - 50000);
    final changePercent = _marketPrice?.changePercent ?? 0.0;
    final points = _marketPrice?.history.map((e) => e.price).toList() ??
        <double>[price24k.toDouble(), price24k.toDouble()];
    final karatPrices = _marketPrice?.karatPrices ??
        const <int>[24, 22, 18, 16]
            .map(
              (k) => GoldKaratPrice(
                karat: k,
                purityPercent: double.parse((k / 24 * 100).toStringAsFixed(1)),
                pricePerGram: (price24k * k / 24).round(),
              ),
            )
            .toList();

    final gram = double.tryParse(_gramController.text.replaceAll(',', '.')) ?? 0;
    final simulasi = gram * price24k * _karat / 24;

    return SafeArea(
      child: RefreshIndicator(
        color: CeColors.gold,
        onRefresh: () => _loadMarketPrice(_range),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CePageHeader(title: 'Harga Pasar', subtitle: _subtitleText()),
              if (_errorMessage != null && _marketPrice == null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(fontSize: 12, color: CeColors.red),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _loadMarketPrice(_range),
                        child: const Text('Coba Lagi', style: TextStyle(color: CeColors.gold)),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: CeColors.card, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Emas 24K per gram', style: TextStyle(fontSize: 12, color: CeColors.textMuted)),
                          if (_isLoading)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: CeColors.gold),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatRupiah(price24k), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: CeColors.text)),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Text(
                              '${changePercent >= 0 ? '▲' : '▼'} ${changePercent.abs().toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: changePercent >= 0 ? CeColors.green : CeColors.red,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final r in _ranges)
                            CeChip(label: r, selected: _range == r, onTap: () => _loadMarketPrice(r)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(height: 150, width: double.infinity, child: CustomPaint(painter: _LineChartPainter(points))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(child: _PriceBox('Harga Beli', price24k, CeColors.gold)),
                    const SizedBox(width: 10),
                    Expanded(child: _PriceBox('Harga Jual (Buyback)', buyback, CeColors.text)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('HARGA PER KADAR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: CeColors.text, letterSpacing: 0.5)),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  decoration: BoxDecoration(color: CeColors.cardDeep, borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      for (final item in karatPrices)
                        ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: CeColors.cardHigh,
                            child: Text('${item.karat}K', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: CeColors.gold)),
                          ),
                          title: Text('Emas ${item.karat}K', style: const TextStyle(fontSize: 12, color: CeColors.text)),
                          subtitle: Text('Kadar ${item.purityPercent.toStringAsFixed(1).replaceAll('.', ',')}%', style: const TextStyle(fontSize: 10, color: CeColors.textMuted)),
                          trailing: Text('${formatRupiah(item.pricePerGram)}/g', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: CeColors.gold)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: CeColors.card, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Simulasi Nilai Emas', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: CeColors.text)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _gramController,
                              onChanged: (_) => setState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: const TextStyle(fontSize: 13, color: CeColors.text),
                              decoration: InputDecoration(
                                labelText: 'Berat (gram)',
                                labelStyle: const TextStyle(fontSize: 12, color: CeColors.textMuted),
                                filled: true,
                                fillColor: CeColors.cardDeep,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(color: CeColors.cardDeep, borderRadius: BorderRadius.circular(10)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _karat,
                                dropdownColor: CeColors.card,
                                style: const TextStyle(fontSize: 13, color: CeColors.text, fontFamily: 'PlusJakartaSans'),
                                items: const [24, 22, 18, 16].map((k) => DropdownMenuItem(value: k, child: Text('${k}K'))).toList(),
                                onChanged: (v) => setState(() => _karat = v ?? 24),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text('Estimasi Nilai', style: TextStyle(fontSize: 11, color: CeColors.textMuted)),
                      const SizedBox(height: 2),
                      Text(formatRupiah(simulasi), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: CeColors.gold)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceBox extends StatelessWidget {
  const _PriceBox(this.label, this.price, this.color);

  final String label;
  final num price;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: CeColors.card, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: CeColors.textMuted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('${formatRupiah(price)}/g', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
          ),
        ],
      ),
    );
  }
}

/// Grafik garis emas dengan area bergradasi di bawahnya.
class _LineChartPainter extends CustomPainter {
  _LineChartPainter(this.points);

  final List<double> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final minV = points.reduce((a, b) => a < b ? a : b);
    final maxV = points.reduce((a, b) => a > b ? a : b);
    final span = (maxV - minV) == 0 ? 1 : maxV - minV;

    Offset at(int i) => Offset(
          size.width * i / (points.length - 1),
          size.height - 8 - (points[i] - minV) / span * (size.height - 16),
        );

    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final grid = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    for (var g = 1; g < 4; g++) {
      final y = size.height * g / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    canvas.drawPath(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x55F2CA50), Color(0x00F2CA50)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = CeColors.gold
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(points.length - 1), 4, Paint()..color = CeColors.gold);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) => old.points != points;
}
