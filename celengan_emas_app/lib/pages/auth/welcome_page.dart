import 'package:flutter/material.dart';

import 'package:celengan_emas_app/main.dart' as app;

import '../../models/gold_asset.dart';
import '../../models/gold_market_price.dart';
import '../../services/api_service.dart';
import '../../services/market_price_repository.dart';
import '../common.dart';
import 'login.dart';
import 'signup_page.dart';

// Gradasi emas dari Figma: #F2CA50 -> #FFE088 -> #D4AF37 (kiri ke kanan)
const LinearGradient _goldGradient = LinearGradient(
  colors: [Color(0xFFF2CA50), Color(0xFFFFE088), Color(0xFFD4AF37)],
);

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  static const Color _surface = Color(0xFF121315);
  static const Color _primary = Color(0xFFF2CA50);
  static const Color _surfaceContainerHigh = Color(0xFF292A2C);
  static const Color _onSurface = Color(0xFFE3E2E5);
  static const Color _secondary = Color(0xFFC6C6CA);

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final token = await ApiService.readToken();
    if (token == null || !mounted) {
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const app.HomeScreen()),
    );
  }

  void _showPublicGoldPriceSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PublicGoldPriceSheet(
        onLoginTap: () {
          Navigator.of(context).pop();
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LoginPage()),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            final bool isCompact = viewport.maxWidth < 360;
            final double logoSize = isCompact ? 96 : 112; // Figma: 112 px
            final double headlineSize = isCompact ? 23 : 25; // Figma: 24 px

            return Stack(
              children: [
                // Ambient gold aura behind the hero content.
                const Positioned(
                  top: -180,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: SizedBox(
                      height: 420,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment.center,
                            radius: 0.55,
                            colors: [
                              Color(0x33F2CA50),
                              Color(0x14F2CA50),
                              Colors.transparent,
                            ],
                            stops: [0.0, 0.45, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: viewport.maxHeight,
                      ),
                      child: Center(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 440),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 24,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _buildHeroLogo(logoSize),
                              const SizedBox(height: 20),
                              _buildBrandLabel(),
                              const SizedBox(height: 14),
                              Text(
                                'Simpan & Pantau',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: headlineSize,
                                  fontWeight: FontWeight.bold,
                                  color: _onSurface,
                                  height: 1.25,
                                ),
                              ),
                              // "Investasi Emas" bergradasi emas seperti di Figma
                              ShaderMask(
                                blendMode: BlendMode.srcIn,
                                shaderCallback: (bounds) =>
                                    _goldGradient.createShader(bounds),
                                child: Text(
                                  'Investasi Emas',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: headlineSize,
                                    fontWeight: FontWeight.bold,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  'Pencatat portofolio emas & perhiasan fisik Anda.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: _secondary,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 32),

                              // Primary action: masuk ke akun yang sudah ada.
                              Container(
                                width: double.infinity,
                                height: 52,
                                decoration: BoxDecoration(
                                  gradient: _goldGradient,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x33F2CA50),
                                      blurRadius: 20,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => const LoginPage(),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: const Color(0xFF3C2F00),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Masuk ke Akun',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Icon(Icons.login, size: 18),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Secondary action: registrasi akun baru.
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const SignUpPage(),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _surfaceContainerHigh,
                                    foregroundColor: _onSurface,
                                    side: const BorderSide(
                                      color: Color(0x33F2CA50),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: const Text(
                                    'Buat Akun Baru',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Tautan "Cek Harga Emas Hari Ini" dari Figma.
                              TextButton(
                                onPressed: _showPublicGoldPriceSheet,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Cek Harga Emas Hari Ini',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: _primary,
                                      ),
                                    ),
                                    SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_forward,
                                      size: 14,
                                      color: _primary,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              _buildSecurityFooter(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeroLogo(double logoSize) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: logoSize + 56,
          height: logoSize + 56,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Color(0x33F2CA50),
                Color(0x0AF2CA50),
                Colors.transparent,
              ],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        Container(
          width: logoSize,
          height: logoSize,
          padding: const EdgeInsets.all(8),
          // Kotak logo sesuai Figma: #1B1C1E, sudut 16 px
          decoration: BoxDecoration(
            color: const Color(0xFF1B1C1E),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40F2CA50),
                blurRadius: 32,
                spreadRadius: 2,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Image.asset(
            'assets/logo_celengan_emas.png',
            fit: BoxFit.contain,
          ),
        ),
      ],
    );
  }

  Widget _buildBrandLabel() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 24,
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.transparent, Color(0x66F2CA50)],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'CELENGAN EMAS',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 3.5,
              color: _primary,
            ),
          ),
        ),
        Container(
          width: 24,
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0x66F2CA50), Colors.transparent],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityFooter() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_outline, size: 13, color: Color(0x99C6C6CA)),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            'Terenkripsi & Terlindungi',
            maxLines: 2,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Color(0x99C6C6CA),
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _PublicGoldPriceSheet extends StatefulWidget {
  const _PublicGoldPriceSheet({required this.onLoginTap});

  final VoidCallback onLoginTap;

  @override
  State<_PublicGoldPriceSheet> createState() => _PublicGoldPriceSheetState();
}

class _PublicGoldPriceSheetState extends State<_PublicGoldPriceSheet> {
  final MarketPriceRepository _repository = const MarketPriceRepository();
  GoldMarketPrice? _marketPrice;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadPrice();
  }

  Future<void> _loadPrice() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await _repository.fetchMarketPrice(range: '1B');
      if (!mounted) return;
      setState(() {
        _marketPrice = result;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat harga emas terkini. Periksa koneksi Anda.';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final price = _marketPrice;
    final updatedDate = price != null && price.updatedAt.isNotEmpty
        ? formatIndonesianDate(price.updatedAt.split('T').first)
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Harga Emas Hari Ini',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: CeColors.text,
                      ),
                    ),
                    if (updatedDate != null)
                      Text(
                        'Diperbarui $updatedDate',
                        style: const TextStyle(
                          fontSize: 12,
                          color: CeColors.textMuted,
                        ),
                      ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: CeColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: CeColors.gold,
                    ),
                  ),
                ),
              )
            else if (_errorMessage != null || price == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: CeColors.cardDeep,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      color: CeColors.red,
                      size: 28,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage ?? 'Data harga emas tidak tersedia.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: CeColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _loadPrice,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Coba Lagi'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CeColors.gold,
                        foregroundColor: CeColors.goldDark,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: CeColors.cardDeep,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: CeColors.gold.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Emas 24K per gram',
                          style: TextStyle(
                            fontSize: 12,
                            color: CeColors.textMuted,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (price.changePercent >= 0
                                    ? CeColors.green
                                    : CeColors.red)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '${price.changePercent >= 0 ? '▲' : '▼'} ${price.changePercent.abs().toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: price.changePercent >= 0
                                  ? CeColors.green
                                  : CeColors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatRupiah(price.pricePerGram24k),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: CeColors.gold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Harga Buyback: ${formatRupiah(price.buybackPrice)}/gr',
                      style: const TextStyle(
                        fontSize: 13,
                        color: CeColors.text,
                      ),
                    ),
                  ],
                ),
              ),
              if (price.karatPrices.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'HARGA PER KADAR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: CeColors.textMuted,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: CeColors.cardDeep,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      for (final k in price.karatPrices)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${k.karat}K (${k.purityPercent.toStringAsFixed(1)}%)',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: CeColors.text,
                                ),
                              ),
                              Text(
                                formatRupiah(k.pricePerGram),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: CeColors.gold,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: 18),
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
                    child: ElevatedButton(
                      onPressed: widget.onLoginTap,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CeColors.gold,
                        foregroundColor: CeColors.goldDark,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Mulai Menabung / Login',
                        style: TextStyle(fontWeight: FontWeight.bold),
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
}
