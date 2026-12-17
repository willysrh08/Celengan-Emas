import 'package:flutter/material.dart';

import 'models/gold_asset.dart';
import 'models/gold_market_price.dart';
import 'models/gold_transaction.dart';
import 'pages/common.dart';
import 'pages/gold_asset_form_sheet.dart';
import 'pages/gold_calculator_sheet.dart';
import 'pages/harga_pasar_page.dart';
import 'pages/koleksi_page.dart';
import 'pages/notifications_sheet.dart';
import 'pages/profil_page.dart';
import 'pages/simpan_sertifikat_page.dart';
import 'pages/transaksi_page.dart';
import 'services/api_service.dart';
import 'services/gold_asset_repository.dart';
import 'services/market_price_repository.dart';
import 'services/transaction_repository.dart';
import 'widgets/gold_brand_image.dart';
import 'pages/auth/welcome_page.dart' as services_welcome;

void main() => runApp(const CelenganEmasApp());

// ==========================================
// APLIKASI UTAMA & TEMA
// ==========================================
class CelenganEmasApp extends StatelessWidget {
  const CelenganEmasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Celengan Emas',
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'PlusJakartaSans',
        scaffoldBackgroundColor: const Color(0xFF121315),
        primaryColor: const Color(0xFFF2CA50),
      ),
      // Semua halaman dibungkus bingkai HP supaya di layar lebar (browser/laptop)
      // tampil seukuran handphone, bukan melebar penuh.
      builder: (context, child) => PhoneFrame(child: child ?? const SizedBox()),
      home: const services_welcome.WelcomePage(),
    );
  }
}

// ==========================================
// BINGKAI HANDPHONE (ukuran layar dari Figma: 402 x 874)
// ==========================================
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  static const double phoneWidth = 402;
  static const double phoneHeight = 874;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = media.size;

    // Di HP asli (layar sempit) aplikasi tetap memenuhi layar seperti biasa.
    if (screen.width <= 500) return child;

    final height = screen.height - 32 < phoneHeight ? screen.height - 32 : phoneHeight;

    return ColoredBox(
      color: const Color(0xFF0A0A0B),
      child: Center(
        child: Container(
          width: phoneWidth,
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: const Color(0xFF2A2B2E), width: 6),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 20)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            // Halaman di dalam bingkai "mengira" layarnya selebar HP.
            child: MediaQuery(
              data: media.copyWith(
                size: Size(phoneWidth - 12, height - 12),
                padding: EdgeInsets.zero,
                viewPadding: EdgeInsets.zero,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 3. DASHBOARD UTAMA (HOMESCREEN)
// ==========================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.initialIndex = 0});

  /// Tab yang terbuka pertama kali (0 = Beranda).
  final int initialIndex;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isBalanceHidden = false;
  late int _currentIndex = widget.initialIndex;

  final GoldAssetRepository _assetRepository = const GoldAssetRepository();
  final TransactionRepository _transactionRepository =
      const TransactionRepository();
  final MarketPriceRepository _marketPriceRepository =
      const MarketPriceRepository();

  GoldPortfolio? _portfolio;
  GoldTransactionSummary? _transactionSummary;
  GoldMarketPrice? _marketPrice;
  String _userName = 'Pengguna';
  int _unreadNotificationCount = 0;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    if (mounted && _portfolio == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    String? error;

    try {
      final user = await ApiService.getUser();
      final name = user['name'];
      if (mounted && name is String && name.trim().isNotEmpty) {
        setState(() => _userName = name.trim());
      }
    } catch (_) {
      // Abaikan jika profil gagal dimuat terpisah; error utama ditangani di bawah.
    }

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _assetRepository.fetchPortfolio(),
        _transactionRepository.fetchTransactions(),
        _marketPriceRepository.fetchMarketPrice(),
      ]);

      if (!mounted) {
        return;
      }
      setState(() {
        _portfolio = results[0] as GoldPortfolio;
        _transactionSummary = results[1] as GoldTransactionSummary;
        _marketPrice = results[2] as GoldMarketPrice;
        _isLoading = false;
        _errorMessage = null;
      });
      await _refreshNotificationCount();
      return;
    } on ApiException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'Gagal memuat data portofolio emas.';
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _errorMessage = error;
    });
  }

  Future<void> _handleCreateAsset({
    double? initialWeight,
    double? initialPurchasePrice,
  }) async {
    final created = await showGoldAssetFormSheet(
      context,
      initialWeight: initialWeight,
      initialPurchasePrice: initialPurchasePrice,
      onSubmitWithCertificate: (asset, certificate) => _assetRepository.createAsset(
        asset,
        certificate: certificate,
      ),
    );
    if (created == true && mounted) {
      await _loadDashboardData();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aset emas berhasil dicatat.')),
      );
    }
  }

  Future<void> _refreshNotificationCount() async {
    try {
      final feed = await ApiService.fetchNotifications();
      if (mounted) {
        setState(() => _unreadNotificationCount = feed.unreadCount);
      }
    } catch (_) {
      // Abaikan jika gagal memuat jumlah notifikasi secara terpisah.
    }
  }

  Future<void> _handleOpenNotifications() async {
    final remainingUnread = await showNotificationsSheet(context);
    if (remainingUnread != null && mounted) {
      setState(() => _unreadNotificationCount = remainingUnread);
    } else {
      await _refreshNotificationCount();
    }
  }

  Future<void> _handleOpenCertificates() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SimpanSertifikatPage(
          assets: _portfolio?.assets ?? const <GoldAsset>[],
          onCertificatesChanged: _loadDashboardData,
        ),
      ),
    );
  }

  Future<void> _handleOpenCalculator() async {
    final buyPrice = _portfolio?.goldPricePerGram ??
        _marketPrice?.pricePerGram24k ??
        kGoldPricePerGram;
    final buybackPrice = _marketPrice?.buybackPrice ?? (buyPrice - 50000);

    final result = await showGoldCalculatorSheet(
      context,
      buyPricePerGram: buyPrice,
      buybackPricePerGram: buybackPrice,
    );
    if (result != null && mounted) {
      await _handleCreateAsset(
        initialWeight: result.weight,
        initialPurchasePrice: result.purchasePrice,
      );
    }
  }

  Future<void> _handleUpdateAsset(
    GoldAsset asset, [
    GoldAssetCertificateInput? certificate,
  ]) async {
    await _assetRepository.updateAsset(asset, certificate: certificate);
    await _loadDashboardData();
  }

  Future<void> _handleDeleteAsset(int assetId) async {
    await _assetRepository.deleteAsset(assetId);
    await _loadDashboardData();
  }

  String _formatCompactProfit(double profit) {
    final absProfit = profit.abs();
    final sign = profit >= 0 ? '+' : '-';
    if (absProfit >= 1000000) {
      final jt = (absProfit / 1000000)
          .toStringAsFixed(2)
          .replaceAll('.', ',')
          .replaceAll(RegExp(r',?0+$'), '');
      return '${sign}Rp $jt Jt';
    }
    return '$sign${formatRupiah(absProfit)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121315),
      // Header "Halo, ..." hanya untuk Beranda; tab lain punya judul sendiri.
      appBar: _currentIndex != 0 ? null : PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: AppBar(
          backgroundColor: const Color(0xFF121315), elevation: 0, automaticallyImplyLeading: false,
          title: Row(
            children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF292A2C).withValues(alpha: 0.6)),
                child: const Center(child: Text('🪙', style: TextStyle(fontSize: 21))),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(children: [
                    const Text('Halo, ', style: TextStyle(fontSize: 12, color: Color(0xFFD0C5AF))),
                    Text(_userName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFFE3E2E5))),
                  ]),
                  const Text('Celengan Emas', style: TextStyle(fontSize: 11, color: Color(0xFFF2CA50), fontWeight: FontWeight.w500)),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Stack(
                children: [
                  const Icon(Icons.notifications_outlined, color: Color(0xFFD0C5AF), size: 22),
                  if (_unreadNotificationCount > 0)
                    Positioned(top: 2, right: 2, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFF2CA50), shape: BoxShape.circle))),
                ],
              ),
              onPressed: _handleOpenNotifications,
            ),
          ],
        ),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildHomeBody(),
          KoleksiPage(
            assets: _portfolio?.assets ?? const <GoldAsset>[],
            goldPricePerGram:
                _portfolio?.goldPricePerGram ?? _marketPrice?.pricePerGram24k,
            isLoading: _isLoading,
            errorMessage: _errorMessage,
            onRefresh: _loadDashboardData,
            onUpdateAsset: _handleUpdateAsset,
            onUpdateAssetWithCertificate: _handleUpdateAsset,
            onDeleteAsset: _handleDeleteAsset,
          ),
          TransaksiPage(
            summary: _transactionSummary,
            isLoading: _isLoading,
            errorMessage: _errorMessage,
            onRefresh: _loadDashboardData,
            ownerName: _userName,
          ),
          HargaPasarPage(initialMarketPrice: _marketPrice),
          ProfilPage(
            assets: _portfolio?.assets ?? const <GoldAsset>[],
            onProfileUpdated: (updatedUser) {
              final updatedName = updatedUser['name'];
              if (mounted &&
                  updatedName is String &&
                  updatedName.trim().isNotEmpty) {
                setState(() => _userName = updatedName.trim());
              }
            },
          ),
        ],
      ),
      bottomNavigationBar: Container(
        height: 64,
        decoration: BoxDecoration(
          color: const Color(0xFF0D0E10).withValues(alpha: 0.9),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 12, offset: const Offset(0, -2))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(0, Icons.home, 'Beranda'),
            _buildNavItem(1, Icons.inventory_2, 'Koleksi Emas'),
            _buildNavItem(2, Icons.receipt_long, 'Transaksi'),
            _buildNavItem(3, Icons.bar_chart, 'Harga Pasar'),
            _buildNavItem(4, Icons.account_circle, 'Profil / Akun'),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeBody() {
    if (_isLoading && _portfolio == null) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFF2CA50)),
      );
    }

    if (_errorMessage != null && _portfolio == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFFD0C5AF)),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadDashboardData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF2CA50),
                  foregroundColor: const Color(0xFF3C2F00),
                ),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final portfolio = _portfolio;
    final totalValue = (portfolio?.totalEstimatedValue ?? 0).round();
    final totalWeight = portfolio?.totalWeight ?? 0.0;
    final estimatedProfit = portfolio?.estimatedProfit ?? 0.0;
    final profitPercent = portfolio?.profitPercent ?? 0.0;
    final isProfitPositive = estimatedProfit >= 0;
    final profitColor =
        isProfitPositive ? const Color(0xFF34D399) : CeColors.red;
    final price24k =
        portfolio?.goldPricePerGram ?? _marketPrice?.pricePerGram24k ?? kGoldPricePerGram;
    final priceChange =
        portfolio?.priceChangePercent ?? _marketPrice?.changePercent ?? 0.0;
    final assets = portfolio?.assets ?? const <GoldAsset>[];

    final categoryPercentages = <String, double>{
      for (final category in kGoldCategories)
        category: portfolio?.composition[category]?.percentage ?? 0.0,
    };
    final activeCategories = kGoldCategories
        .where((category) => (categoryPercentages[category] ?? 0.0) > 0)
        .toList();

    return RefreshIndicator(
      color: const Color(0xFFF2CA50),
      onRefresh: _loadDashboardData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Net Worth Hero Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1F2022), borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 15, offset: const Offset(0, 5))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Estimasi Nilai Emas', style: TextStyle(fontSize: 13, color: Color(0xFFD0C5AF))),
                      IconButton(
                        padding: EdgeInsets.zero, constraints: const BoxConstraints(),
                        icon: Icon(_isBalanceHidden ? Icons.visibility_off : Icons.visibility, color: const Color(0xFFD0C5AF), size: 20),
                        onPressed: () => setState(() => _isBalanceHidden = !_isBalanceHidden),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isBalanceHidden ? 'Rp ••••••••••' : formatRupiah(totalValue),
                    style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800, color: Color(0xFFE3E2E5), letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.only(top: 12),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFF4D4635), width: 0.3))),
                    child: Row(
                      children: [
                        Expanded(child: _buildInfoCard(
                          icon: Icons.scale, iconColor: const Color(0xFFF2CA50), iconBg: const Color(0xFFF2CA50).withValues(alpha: 0.1),
                          title: 'Total Berat', badge: '24K', value: formatGram(totalWeight), unit: 'g',
                        )),
                        const SizedBox(width: 10),
                        Expanded(child: _buildInfoCard(
                          icon: isProfitPositive ? Icons.trending_up : Icons.trending_down,
                          iconColor: profitColor,
                          iconBg: profitColor.withValues(alpha: 0.15),
                          title: 'Keuntungan', customContent: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 2),
                              Text(
                                _isBalanceHidden ? '••••' : _formatCompactProfit(estimatedProfit),
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: profitColor),
                              ),
                              Text(
                                '(${profitPercent >= 0 ? '+' : ''}${profitPercent.toStringAsFixed(1)}%)',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: profitColor),
                              ),
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Live Price Ticker (ketuk untuk membuka tab Grafik Harga Pasar)
            GestureDetector(
              onTap: () => setState(() => _currentIndex = 3),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: const Color(0xFF0D0E10), borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        const Text('Harga Toko Hari Ini', style: TextStyle(fontSize: 12, color: Color(0xFFD0C5AF))),
                      ],
                    ),
                    Row(
                      children: [
                        Text('24K: ${formatRupiah(price24k).replaceFirst('Rp ', 'Rp')}/g', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFF2CA50))),
                        const SizedBox(width: 8),
                        Text(
                          '${priceChange >= 0 ? '▲' : '▼'} ${priceChange.abs().toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: priceChange >= 0 ? const Color(0xFF34D399) : CeColors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 3. Action Buttons
            Column(
              children: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF2CA50), foregroundColor: const Color(0xFF3C2F00),
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 4,
                  ),
                  onPressed: _handleCreateAsset,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(Icons.add_circle, size: 20),
                      SizedBox(width: 8),
                      Text('Catat Aset Emas', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildActionButton(
                        Icons.calculate,
                        'Kalkulator Emas',
                        onPressed: _handleOpenCalculator,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildActionButton(
                        Icons.verified_user,
                        'Simpan Sertifikat',
                        onPressed: _handleOpenCertificates,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 4. Asset Composition
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFF0D0E10), borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('KOMPOSISI PORTOFOLIO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE3E2E5), letterSpacing: 0.5)),
                      Text('Total ${formatGram(totalWeight)} gr', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFF2CA50))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 10,
                    decoration: BoxDecoration(color: const Color(0xFF343537), borderRadius: BorderRadius.circular(99)),
                    child: totalWeight <= 0 || activeCategories.isEmpty
                        ? const SizedBox.expand()
                        : Row(
                            children: [
                              for (var i = 0; i < activeCategories.length; i++) ...[
                                if (i > 0) const SizedBox(width: 2),
                                Expanded(
                                  flex: ((categoryPercentages[activeCategories[i]] ?? 0.0) * 10)
                                      .round()
                                      .clamp(1, 1000),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: categoryColor(activeCategories[i]),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      for (final category in kGoldCategories)
                        _CompositionLegend(
                          color: categoryColor(category),
                          title: '${shortCategoryLabel(category)} ',
                          percentage:
                              '${(categoryPercentages[category] ?? 0.0).round()}%',
                          textColor: categoryColor(category),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 5. Recent Assets List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(children: const [
                  Icon(Icons.history, color: Color(0xFFF2CA50), size: 18),
                  SizedBox(width: 6),
                  Text('ASET TERAKHIR DITAMBAHKAN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE3E2E5), letterSpacing: 0.5)),
                ]),
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 0)),
                  onPressed: () => setState(() => _currentIndex = 1),
                  child: Row(children: const [
                    Text('Lihat Semua', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFF2CA50))),
                    Icon(Icons.arrow_forward, size: 14, color: Color(0xFFF2CA50)),
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (assets.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: const Color(0xFF0D0E10), borderRadius: BorderRadius.circular(12)),
                child: const Text(
                  'Belum ada aset emas tercatat. Ketuk "Catat Aset Emas" untuk menambah.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Color(0xFFD0C5AF)),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: assets.length > 5 ? 5 : assets.length,
                itemBuilder: (context, index) {
                  final item = assets[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFF0D0E10), borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              GoldBrandImage(
                                brand: item.category,
                                size: 44,
                                borderRadius: 8,
                                padding: 3,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFE3E2E5)), overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 2),
                                    Text('${formatGram(item.weight)} gr • ${item.displayLocation}', style: const TextStyle(fontSize: 12, color: Color(0xFFD0C5AF)), overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(formatRupiah(item.purchasePrice.round()), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFF2CA50))),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon, required Color iconColor, required Color iconBg,
    required String title, String? badge, String? value, String? unit, Widget? customContent,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFF292A2C).withValues(alpha: 0.6), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 11, color: Color(0xFFD0C5AF))),
                    if (badge != null) Text(badge, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFFF2CA50))),
                  ],
                ),
                customContent ?? Column(
                  children: [
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(value ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFFE3E2E5))),
                        const SizedBox(width: 2),
                        Text(unit ?? '', style: const TextStyle(fontSize: 12, color: Color(0xFFD0C5AF))),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    IconData icon,
    String label, {
    VoidCallback? onPressed,
  }) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0xFF1F2022), foregroundColor: const Color(0xFFE3E2E5),
        side: BorderSide.none, padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onPressed ?? () {},
      icon: Icon(icon, color: const Color(0xFFF2CA50), size: 18),
      label: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    bool isSelected = _currentIndex == index;
    Color color = isSelected ? const Color(0xFFF2CA50) : const Color(0xFFD0C5AF);
    return InkWell(
      onTap: () => setState(() => _currentIndex = index),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: color)),
          if (isSelected)
            Container(margin: const EdgeInsets.only(top: 2), width: 4, height: 4, decoration: const BoxDecoration(color: Color(0xFFF2CA50), shape: BoxShape.circle)),
        ],
      ),
    );
  }
}

// Widget kecil tambahan untuk merapikan legenda komposisi portofolio
class _CompositionLegend extends StatelessWidget {
  final Color color;
  final String title;
  final String percentage;
  final Color textColor;

  const _CompositionLegend({required this.color, required this.title, required this.percentage, required this.textColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 4, backgroundColor: color),
        const SizedBox(width: 6),
        Text(title, style: const TextStyle(fontSize: 12, color: Color(0xFFE3E2E5))),
        Text(percentage, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: textColor)),
      ],
    );
  }
}
