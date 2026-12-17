import 'package:flutter/material.dart';

import '../pages/common.dart';

/// Mapping URL gambar resmi untuk 5 brand Logam Mulia yang didukung.
const Map<String, String> kGoldBrandImageUrls = <String, String>{
  'PT Aneka Tambang Tbk (ANTAM)':
      'https://vncojewellery.com/storage/images/storeproduct/1006/product/1656324340133_1gr_2.jpeg',
  'Galeri 24':
      'https://www.static-src.com/wcsstore/Indraprastha/images/catalog/full//103/MTA-44691817/galeri24-pegadaian_galeri24-pegadaian_full01.jpg',
  'UBS Gold':
      'https://galeri24.co.id/_ipx/f_webp/arjuna/images/d78a2e421993b5a21d0553dc23a04ab5',
  'King Halim & MiniGold':
      'https://down-id.img.susercontent.com/file/id-11134207-7r991-lntnyp0cae8706',
  'Lotus Archi':
      'https://pandaiemas.id/images/beli-emas/ml-lotusarchi-1g.webp',
};

/// Mencocokkan string kategori/penerbit/judul ke key brand pada [kGoldBrandImageUrls].
String? resolveGoldBrandKey(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  if (kGoldBrandImageUrls.containsKey(raw)) return raw;

  final lower = raw.toLowerCase();
  if (lower.contains('antam')) return 'PT Aneka Tambang Tbk (ANTAM)';
  if (lower.contains('galeri')) return 'Galeri 24';
  if (lower.contains('ubs')) return 'UBS Gold';
  if (lower.contains('king') || lower.contains('minigold')) {
    return 'King Halim & MiniGold';
  }
  if (lower.contains('lotus')) return 'Lotus Archi';
  return null;
}

/// Widget thumbnail gambar brand emas dengan latar belakang halus, loading, dan fallback ikon.
class GoldBrandImage extends StatelessWidget {
  const GoldBrandImage({
    super.key,
    required this.brand,
    this.size = 44,
    this.borderRadius = 8,
    this.padding = 3,
  });

  final String? brand;
  final double size;
  final double borderRadius;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final resolvedKey = resolveGoldBrandKey(brand);
    final imageUrl = resolvedKey != null ? kGoldBrandImageUrls[resolvedKey] : null;
    final innerSize = (size - padding * 2).clamp(16.0, size);

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((borderRadius - 2).clamp(4.0, borderRadius)),
        child: imageUrl != null
            ? Image.network(
                imageUrl,
                width: innerSize,
                height: innerSize,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: CeColors.gold,
                      ),
                    ),
                  );
                },
                errorBuilder: (_, _, _) => Icon(
                  Icons.monetization_on_rounded,
                  size: innerSize * 0.55,
                  color: CeColors.goldDark,
                ),
              )
            : Icon(
                Icons.monetization_on_rounded,
                size: innerSize * 0.55,
                color: CeColors.goldDark,
              ),
      ),
    );
  }
}
