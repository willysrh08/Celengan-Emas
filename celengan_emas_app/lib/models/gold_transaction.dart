import 'gold_asset.dart';

/// Model satu riwayat transaksi pembelian/penjualan emas.
class GoldTransaction {
  const GoldTransaction({
    required this.id,
    this.goldAssetId,
    required this.title,
    required this.type,
    required this.weight,
    required this.amount,
    required this.transactionDate,
  });

  final int id;
  final int? goldAssetId;
  final String title;
  final String type;
  final double weight;
  final double amount;
  final String transactionDate;

  bool get isPurchase => type == 'Pembelian';
  String get formattedDate => formatIndonesianDate(transactionDate);

  factory GoldTransaction.fromJson(Map<String, dynamic> json) {
    return GoldTransaction(
      id: (json['id'] as num?)?.toInt() ?? 0,
      goldAssetId: (json['gold_asset_id'] as num?)?.toInt(),
      title: (json['title'] ?? '') as String,
      type: (json['type'] ?? 'Pembelian') as String,
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      transactionDate: (json['transaction_date'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'gold_asset_id': goldAssetId,
      'title': title,
      'type': type,
      'weight': weight,
      'amount': amount,
      'transaction_date': transactionDate,
    };
  }
}

/// Ringkasan dan daftar riwayat transaksi dari `GET /api/transactions`.
class GoldTransactionSummary {
  const GoldTransactionSummary({
    required this.totalPurchase,
    required this.totalSale,
    required this.transactions,
  });

  final double totalPurchase;
  final double totalSale;
  final List<GoldTransaction> transactions;

  factory GoldTransactionSummary.fromJson(Map<String, dynamic> json) {
    final rawItems = json['transactions'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map(
              (item) => GoldTransaction.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : <GoldTransaction>[];

    return GoldTransactionSummary(
      totalPurchase: (json['total_purchase'] as num?)?.toDouble() ?? 0.0,
      totalSale: (json['total_sale'] as num?)?.toDouble() ?? 0.0,
      transactions: items,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'total_purchase': totalPurchase,
      'total_sale': totalSale,
      'transactions': transactions.map((item) => item.toJson()).toList(),
    };
  }
}
