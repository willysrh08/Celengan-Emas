/// Harga emas per kadar karat (24K, 22K, 18K, 16K).
class GoldKaratPrice {
  const GoldKaratPrice({
    required this.karat,
    required this.purityPercent,
    required this.pricePerGram,
  });

  final int karat;
  final double purityPercent;
  final int pricePerGram;

  factory GoldKaratPrice.fromJson(Map<String, dynamic> json) {
    return GoldKaratPrice(
      karat: (json['karat'] as num?)?.toInt() ?? 24,
      purityPercent: (json['purity_percent'] as num?)?.toDouble() ?? 100.0,
      pricePerGram: (json['price_per_gram'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'karat': karat,
      'purity_percent': purityPercent,
      'price_per_gram': pricePerGram,
    };
  }
}

/// Satu titik harga historis emas harian untuk grafik.
class GoldPricePoint {
  const GoldPricePoint({
    required this.date,
    required this.price,
  });

  final String date;
  final double price;

  factory GoldPricePoint.fromJson(Map<String, dynamic> json) {
    return GoldPricePoint(
      date: (json['date'] ?? '') as String,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'price': price,
    };
  }
}

/// Data harga pasar emas dari `GET /api/gold-prices`.
class GoldMarketPrice {
  const GoldMarketPrice({
    required this.range,
    required this.pricePerGram24k,
    required this.buybackPrice,
    required this.changePercent,
    required this.updatedAt,
    required this.karatPrices,
    required this.history,
  });

  final String range;
  final int pricePerGram24k;
  final int buybackPrice;
  final double changePercent;
  final String updatedAt;
  final List<GoldKaratPrice> karatPrices;
  final List<GoldPricePoint> history;

  factory GoldMarketPrice.fromJson(Map<String, dynamic> json) {
    final rawKarats = json['karat_prices'];
    final karats = rawKarats is List
        ? rawKarats
            .whereType<Map>()
            .map(
              (item) => GoldKaratPrice.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : <GoldKaratPrice>[];

    final rawHistory = json['history'];
    final points = rawHistory is List
        ? rawHistory
            .whereType<Map>()
            .map(
              (item) => GoldPricePoint.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : <GoldPricePoint>[];

    return GoldMarketPrice(
      range: (json['range'] ?? '1B') as String,
      pricePerGram24k:
          (json['price_per_gram_24k'] as num?)?.toInt() ?? 1320000,
      buybackPrice: (json['buyback_price'] as num?)?.toInt() ?? 1270000,
      changePercent: (json['change_percent'] as num?)?.toDouble() ?? 0.0,
      updatedAt: (json['updated_at'] ?? '') as String,
      karatPrices: karats,
      history: points,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'range': range,
      'price_per_gram_24k': pricePerGram24k,
      'buyback_price': buybackPrice,
      'change_percent': changePercent,
      'updated_at': updatedAt,
      'karat_prices': karatPrices.map((k) => k.toJson()).toList(),
      'history': history.map((p) => p.toJson()).toList(),
    };
  }
}
