import '../models/gold_market_price.dart';
import 'api_service.dart';

/// Repository untuk membaca harga pasar dan riwayat harga emas 24K.
class MarketPriceRepository {
  const MarketPriceRepository();

  Future<GoldMarketPrice> fetchMarketPrice({String range = '1B'}) async {
    final payload = await ApiService.getJson(
      '/gold-prices',
      requiresAuth: false,
      queryParameters: <String, String>{'range': range},
    );
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException('Data harga pasar emas tidak valid.');
    }
    return GoldMarketPrice.fromJson(Map<String, dynamic>.from(data));
  }
}
