import 'package:flutter/material.dart';

import '../models/gold_asset.dart';
import '../services/api_service.dart';
import '../services/gold_asset_repository.dart';
import '../widgets/gold_brand_image.dart';
import 'common.dart';
import 'gold_asset_form_sheet.dart';

/// Tab "Koleksi Emas": semua aset, bisa dicari, difilter, diubah, dan dihapus.
class KoleksiPage extends StatefulWidget {
  const KoleksiPage({
    super.key,
    this.assets,
    this.goldPricePerGram,
    this.isLoading = false,
    this.errorMessage,
    this.onRefresh,
    this.onUpdateAsset,
    this.onUpdateAssetWithCertificate,
    this.onDeleteAsset,
  });

  final List<GoldAsset>? assets;
  final int? goldPricePerGram;
  final bool isLoading;
  final String? errorMessage;
  final Future<void> Function()? onRefresh;
  final Future<void> Function(GoldAsset asset)? onUpdateAsset;
  final Future<void> Function(
    GoldAsset asset,
    GoldAssetCertificateInput? certificate,
  )? onUpdateAssetWithCertificate;
  final Future<void> Function(int assetId)? onDeleteAsset;

  @override
  State<KoleksiPage> createState() => _KoleksiPageState();
}

class _KoleksiPageState extends State<KoleksiPage> {
  static final List<String> _filters = <String>[
    'Semua',
    ...kGoldCategories,
  ];
  final GoldAssetRepository _repository = const GoldAssetRepository();

  String _filter = 'Semua';
  String _query = '';
  List<GoldAsset> _localAssets = const <GoldAsset>[];
  int _localPricePerGram = kGoldPricePerGram;
  bool _localLoading = false;
  String? _localError;

  List<GoldAsset> get _sourceAssets => widget.assets ?? _localAssets;
  int get _pricePerGram => widget.goldPricePerGram ?? _localPricePerGram;
  bool get _loading => widget.assets != null ? widget.isLoading : _localLoading;
  String? get _error => widget.assets != null ? widget.errorMessage : _localError;

  @override
  void initState() {
    super.initState();
    if (widget.assets == null) {
      _fetchLocal();
    }
  }

  Future<void> _fetchLocal() async {
    setState(() {
      _localLoading = true;
      _localError = null;
    });
    try {
      final portfolio = await _repository.fetchPortfolio();
      if (!mounted) {
        return;
      }
      setState(() {
        _localAssets = portfolio.assets;
        _localPricePerGram = portfolio.goldPricePerGram;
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
          _localError = 'Gagal memuat daftar koleksi emas.';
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

  List<GoldAsset> get _visible => _sourceAssets.where((a) {
        final okFilter = _filter == 'Semua' || a.category == _filter;
        final okQuery = _query.isEmpty ||
            a.name.toLowerCase().contains(_query.toLowerCase());
        return okFilter && okQuery;
      }).toList();

  int _count(String filter) => filter == 'Semua'
      ? _sourceAssets.length
      : _sourceAssets.where((a) => a.category == filter).length;

  Future<void> _handleEdit(GoldAsset asset) async {
    final updated = await showGoldAssetFormSheet(
      context,
      initialAsset: asset,
      onSubmitWithCertificate: (edited, certificate) async {
        if (widget.onUpdateAssetWithCertificate != null) {
          await widget.onUpdateAssetWithCertificate!(edited, certificate);
        } else if (widget.onUpdateAsset != null && certificate == null) {
          await widget.onUpdateAsset!(edited);
        } else {
          await _repository.updateAsset(edited, certificate: certificate);
          if (widget.onRefresh != null) {
            await widget.onRefresh!();
          } else {
            await _fetchLocal();
          }
        }
      },
    );
    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aset emas berhasil diperbarui.')),
      );
    }
  }

  Future<void> _handleDelete(GoldAsset asset) async {
    if (asset.id == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CeColors.card,
        title: const Text(
          'Hapus aset emas?',
          style: TextStyle(fontSize: 17, color: CeColors.text),
        ),
        content: Text(
          'Aset "${asset.name}" akan dihapus dan dicatat sebagai transaksi penjualan.',
          style: const TextStyle(fontSize: 14, color: CeColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: CeColors.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: CeColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      if (widget.onDeleteAsset != null) {
        await widget.onDeleteAsset!(asset.id!);
      } else {
        await _repository.deleteAsset(asset.id!);
        await _fetchLocal();
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aset emas berhasil dihapus.')),
      );
    } on ApiException catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(exception.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menghapus aset emas.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _visible;
    final totalWeight = items.fold<double>(0, (s, a) => s + a.weight);
    final totalValue = totalWeight * _pricePerGram;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CePageHeader(title: 'Koleksi Emas', subtitle: 'Semua emas fisik & tabunganmu'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: InputDecoration(
                hintText: 'Cari emas, contoh: Antam 50g',
                hintStyle: const TextStyle(fontSize: 14, color: Color(0x99D0C5AF)),
                prefixIcon: const Icon(Icons.search, color: CeColors.textMuted, size: 20),
                filled: true,
                fillColor: CeColors.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => CeChip(
                label: '${_filters[i]} (${_count(_filters[i])})',
                selected: _filter == _filters[i],
                onTap: () => setState(() => _filter = _filters[i]),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              '${items.length} aset • ${formatGram(totalWeight)} gr • estimasi ${formatRupiah(totalValue)}',
              style: const TextStyle(fontSize: 12, color: CeColors.textMuted),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading && _sourceAssets.isEmpty
                ? const Center(child: CircularProgressIndicator(color: CeColors.gold))
                : _error != null && _sourceAssets.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, style: const TextStyle(color: CeColors.textMuted, fontSize: 14)),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _refresh,
                              child: const Text('Coba Lagi', style: TextStyle(color: CeColors.gold)),
                            ),
                          ],
                        ),
                      )
                    : items.isEmpty
                        ? const Center(
                            child: Text('Tidak ada emas yang cocok.', style: TextStyle(color: CeColors.textMuted, fontSize: 14)),
                          )
                        : RefreshIndicator(
                            color: CeColors.gold,
                            onRefresh: _refresh,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                              itemCount: items.length,
                              itemBuilder: (_, i) => _AssetCard(asset: items[i], onTap: () => _showDetail(items[i])),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  void _showDetail(GoldAsset a) {
    final weight = a.weight;
    final buy = a.purchasePrice;
    final now = weight * _pricePerGram;
    final gain = now - buy;

    showModalBottomSheet(
      context: context,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 40, height: 4, decoration: BoxDecoration(color: CeColors.cardHigh, borderRadius: BorderRadius.circular(99))),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                GoldBrandImage(
                  brand: a.category,
                  size: 56,
                  borderRadius: 10,
                  padding: 4,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.name,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: CeColors.text,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${a.category} • ${a.pieces} keping',
                        style: TextStyle(
                          fontSize: 13,
                          color: categoryColor(a.category),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _DetailRow('Total Berat', '${formatGram(weight)} gram'),
            _DetailRow('Harga Beli', formatRupiah(buy)),
            _DetailRow('Estimasi Nilai Sekarang', formatRupiah(now)),
            _DetailRow('Keuntungan', '${gain >= 0 ? '+' : ''}${formatRupiah(gain)}', valueColor: gain >= 0 ? CeColors.green : CeColors.red),
            _DetailRow('Tanggal Beli', a.formattedPurchaseDate),
            _DetailRow('No. Seri', a.displaySerial),
            _DetailRow('Lokasi Simpan', a.displayLocation),
            if (a.certificate != null)
              _DetailRow(
                'Sertifikat',
                '${a.certificate!.serialNumber} (${a.certificate!.isPdf ? 'PDF' : 'Gambar'})',
                valueColor: CeColors.green,
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _handleEdit(a);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: CeColors.text,
                      side: const BorderSide(color: CeColors.cardHigh),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _handleDelete(a);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0x33F87171),
                      foregroundColor: CeColors.red,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Hapus'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetCard extends StatelessWidget {
  const _AssetCard({required this.asset, required this.onTap});

  final GoldAsset asset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final category = asset.category;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: CeColors.cardDeep, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            GoldBrandImage(
              brand: category,
              size: 44,
              borderRadius: 8,
              padding: 3,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(asset.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: CeColors.text)),
                  const SizedBox(height: 2),
                  Text(
                    '${asset.pieces} keping • ${formatGram(asset.weight)} gr • ${asset.formattedPurchaseDate}',
                    style: const TextStyle(fontSize: 12, color: CeColors.textMuted),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(formatRupiah(asset.purchasePrice), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: CeColors.gold)),
                const SizedBox(height: 2),
                Text(shortCategoryLabel(category), style: TextStyle(fontSize: 11, color: categoryColor(category))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.valueColor = CeColors.text});

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: CeColors.textMuted)),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: valueColor)),
        ],
      ),
    );
  }
}
