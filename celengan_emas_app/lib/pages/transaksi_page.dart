import 'package:flutter/material.dart';

import '../models/gold_transaction.dart';
import '../services/api_service.dart';
import '../services/transaction_repository.dart';
import 'common.dart';

/// Tab "Transaksi": riwayat pembelian dan penjualan emas.
class TransaksiPage extends StatefulWidget {
  const TransaksiPage({
    super.key,
    this.summary,
    this.isLoading = false,
    this.errorMessage,
    this.onRefresh,
  });

  final GoldTransactionSummary? summary;
  final bool isLoading;
  final String? errorMessage;
  final Future<void> Function()? onRefresh;

  @override
  State<TransaksiPage> createState() => _TransaksiPageState();
}

class _TransaksiPageState extends State<TransaksiPage> {
  static const _tabs = ['Semua', 'Pembelian', 'Penjualan'];
  final TransactionRepository _repository = const TransactionRepository();

  String _tab = 'Semua';
  GoldTransactionSummary? _localSummary;
  bool _localLoading = false;
  String? _localError;

  GoldTransactionSummary? get _activeSummary => widget.summary ?? _localSummary;
  bool get _loading => widget.summary != null ? widget.isLoading : _localLoading;
  String? get _error => widget.summary != null ? widget.errorMessage : _localError;

  @override
  void initState() {
    super.initState();
    if (widget.summary == null) {
      _fetchLocal();
    }
  }

  Future<void> _fetchLocal() async {
    setState(() {
      _localLoading = true;
      _localError = null;
    });
    try {
      final result = await _repository.fetchTransactions();
      if (!mounted) {
        return;
      }
      setState(() {
        _localSummary = result;
        _localLoading = false;
      });
    } on ApiException catch (exception) {
      if (mounted) {
        setState(() {
          _localError = exception.message;
          _localLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _localError = 'Gagal memuat riwayat transaksi.';
          _localLoading = false;
        });
      }
    }
  }

  Future<void> _refresh() async {
    if (widget.onRefresh != null) {
      await widget.onRefresh!();
      return;
    }
    await _fetchLocal();
  }

  @override
  Widget build(BuildContext context) {
    final allTransactions = _activeSummary?.transactions ?? const <GoldTransaction>[];
    final items = allTransactions
        .where((t) => _tab == 'Semua' || t.type == _tab)
        .toList();
    final totalPurchase = _activeSummary?.totalPurchase ?? 0;
    final totalSale = _activeSummary?.totalSale ?? 0;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CePageHeader(
            title: 'Transaksi',
            subtitle: 'Riwayat beli & jual emasmu',
            trailing: IconButton(
              onPressed: () => showSegeraHadir(context, 'Unduh laporan transaksi'),
              icon: const Icon(Icons.file_download_outlined, color: CeColors.textMuted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(child: _SummaryCard('Total Pembelian', totalPurchase, Icons.south_west, CeColors.green)),
                const SizedBox(width: 10),
                Expanded(child: _SummaryCard('Total Penjualan', totalSale, Icons.north_east, CeColors.red)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final t in _tabs) ...[
                  CeChip(label: t, selected: _tab == t, onTap: () => setState(() => _tab = t)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading && _activeSummary == null
                ? const Center(child: CircularProgressIndicator(color: CeColors.gold))
                : _error != null && _activeSummary == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, style: const TextStyle(color: CeColors.textMuted, fontSize: 13)),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _refresh,
                              child: const Text('Coba Lagi', style: TextStyle(color: CeColors.gold)),
                            ),
                          ],
                        ),
                      )
                    : items.isEmpty
                        ? const Center(child: Text('Belum ada transaksi.', style: TextStyle(color: CeColors.textMuted, fontSize: 13)))
                        : RefreshIndicator(
                            color: CeColors.gold,
                            onRefresh: _refresh,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                              itemCount: items.length,
                              itemBuilder: (_, i) => _TransactionTile(items[i]),
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard(this.label, this.amount, this.icon, this.color);

  final String label;
  final num amount;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: CeColors.card, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(label, style: const TextStyle(fontSize: 10, color: CeColors.textMuted)),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatRupiah(amount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: CeColors.text)),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile(this.t);

  final GoldTransaction t;

  @override
  Widget build(BuildContext context) {
    final isBuy = t.isPurchase;
    final color = isBuy ? CeColors.green : CeColors.red;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: CeColors.cardDeep, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isBuy ? const Color(0x1A4ADE80) : const Color(0x1AF87171),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(isBuy ? Icons.add_shopping_cart : Icons.sell_outlined, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: CeColors.text)),
                const SizedBox(height: 2),
                Text('${t.type} • ${t.formattedDate}', style: const TextStyle(fontSize: 11, color: CeColors.textMuted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isBuy ? '+' : '-'}${formatGram(t.weight)} gr',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
              ),
              const SizedBox(height: 2),
              Text(formatRupiah(t.amount), style: const TextStyle(fontSize: 11, color: CeColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}
