import 'gold_certificate.dart';

/// Format tanggal ISO (`YYYY-MM-DD`) menjadi format ringkas Indonesia (`12 Jan 2026`).
String formatIndonesianDate(String? rawDate) {
  if (rawDate == null || rawDate.trim().isEmpty) {
    return '-';
  }
  final parsed = DateTime.tryParse(rawDate.trim());
  if (parsed == null) {
    return rawDate;
  }
  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
}

/// Model satu aset emas milik pengguna.
class GoldAsset {
  const GoldAsset({
    this.id,
    required this.name,
    required this.category,
    required this.weight,
    this.pieces = 1,
    required this.purchasePrice,
    this.purchaseDate,
    this.location,
    this.serial,
    this.certificate,
  });

  final int? id;
  final String name;
  final String category;
  final double weight;
  final int pieces;
  final double purchasePrice;
  final String? purchaseDate;
  final String? location;
  final String? serial;
  final GoldCertificate? certificate;

  String get formattedPurchaseDate => formatIndonesianDate(purchaseDate);
  String get displayLocation =>
      (location == null || location!.trim().isEmpty) ? 'Brankas' : location!;
  String get displaySerial =>
      (serial == null || serial!.trim().isEmpty) ? '-' : serial!;

  factory GoldAsset.fromJson(Map<String, dynamic> json) {
    return GoldAsset(
      id: (json['id'] as num?)?.toInt(),
      name: (json['name'] ?? '') as String,
      category: (json['category'] ?? 'PT Aneka Tambang Tbk (ANTAM)') as String,
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      pieces: (json['pieces'] as num?)?.toInt() ?? 1,
      purchasePrice: (json['purchase_price'] as num?)?.toDouble() ?? 0.0,
      purchaseDate: json['purchase_date'] as String?,
      location: json['location'] as String?,
      serial: json['serial'] as String?,
      certificate: json['certificate'] is Map
          ? GoldCertificate.fromJson(
              Map<String, dynamic>.from(json['certificate'] as Map),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (id != null) 'id': id,
      'name': name,
      'category': category,
      'weight': weight,
      'pieces': pieces,
      'purchase_price': purchasePrice,
      if (purchaseDate != null && purchaseDate!.isNotEmpty)
        'purchase_date': purchaseDate,
      'location': location,
      'serial': serial,
    };
  }
}

/// Rincian komposisi portofolio per kategori emas.
class GoldCategoryComposition {
  const GoldCategoryComposition({
    required this.weight,
    required this.percentage,
  });

  final double weight;
  final double percentage;

  factory GoldCategoryComposition.fromJson(Map<String, dynamic> json) {
    return GoldCategoryComposition(
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'weight': weight,
      'percentage': percentage,
    };
  }
}

/// Ringkasan portofolio dan daftar aset emas dari `GET /api/gold-assets`.
class GoldPortfolio {
  const GoldPortfolio({
    required this.goldPricePerGram,
    required this.priceChangePercent,
    required this.totalWeight,
    required this.totalPurchasePrice,
    required this.totalEstimatedValue,
    required this.estimatedProfit,
    required this.profitPercent,
    required this.composition,
    required this.assets,
  });

  final int goldPricePerGram;
  final double priceChangePercent;
  final double totalWeight;
  final double totalPurchasePrice;
  final double totalEstimatedValue;
  final double estimatedProfit;
  final double profitPercent;
  final Map<String, GoldCategoryComposition> composition;
  final List<GoldAsset> assets;

  factory GoldPortfolio.fromJson(Map<String, dynamic> json) {
    final rawComposition = json['composition'];
    final compositionMap = <String, GoldCategoryComposition>{};
    if (rawComposition is Map) {
      rawComposition.forEach((key, value) {
        if (value is Map) {
          compositionMap[key.toString()] = GoldCategoryComposition.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final rawAssets = json['assets'];
    final assetList = rawAssets is List
        ? rawAssets
            .whereType<Map>()
            .map((item) => GoldAsset.fromJson(Map<String, dynamic>.from(item)))
            .toList()
        : <GoldAsset>[];

    return GoldPortfolio(
      goldPricePerGram:
          (json['gold_price_per_gram'] as num?)?.toInt() ?? 1320000,
      priceChangePercent:
          (json['price_change_percent'] as num?)?.toDouble() ?? 0.0,
      totalWeight: (json['total_weight'] as num?)?.toDouble() ?? 0.0,
      totalPurchasePrice:
          (json['total_purchase_price'] as num?)?.toDouble() ?? 0.0,
      totalEstimatedValue:
          (json['total_estimated_value'] as num?)?.toDouble() ?? 0.0,
      estimatedProfit: (json['estimated_profit'] as num?)?.toDouble() ?? 0.0,
      profitPercent: (json['profit_percent'] as num?)?.toDouble() ?? 0.0,
      composition: compositionMap,
      assets: assetList,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'gold_price_per_gram': goldPricePerGram,
      'price_change_percent': priceChangePercent,
      'total_weight': totalWeight,
      'total_purchase_price': totalPurchasePrice,
      'total_estimated_value': totalEstimatedValue,
      'estimated_profit': estimatedProfit,
      'profit_percent': profitPercent,
      'composition': composition.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
      'assets': assets.map((asset) => asset.toJson()).toList(),
    };
  }
}
