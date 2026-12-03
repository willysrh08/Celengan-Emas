import '../models/gold_asset.dart';
import 'api_service.dart';

/// Repository untuk seluruh operasi CRUD aset emas pengguna.
class GoldAssetRepository {
  const GoldAssetRepository();

  Future<GoldPortfolio> fetchPortfolio({
    String? category,
    String? search,
  }) async {
    final query = <String, String>{};
    if (category != null && category.isNotEmpty && category != 'Semua') {
      query['category'] = category;
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final payload = await ApiService.getJson(
      '/gold-assets',
      queryParameters: query.isEmpty ? null : query,
    );
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException('Data portofolio emas tidak valid.');
    }
    return GoldPortfolio.fromJson(Map<String, dynamic>.from(data));
  }

  Future<GoldAsset> createAsset(GoldAsset asset) async {
    final payload = await ApiService.postJson('/gold-assets', asset.toJson());
    return _extractAsset(payload);
  }

  Future<GoldAsset> updateAsset(GoldAsset asset) async {
    if (asset.id == null) {
      throw const ApiException('ID aset tidak ditemukan untuk diperbarui.');
    }
    final payload = await ApiService.putJson(
      '/gold-assets/${asset.id}',
      asset.toJson(),
    );
    return _extractAsset(payload);
  }

  Future<void> deleteAsset(int assetId) async {
    await ApiService.deleteJson('/gold-assets/$assetId');
  }

  GoldAsset _extractAsset(Map<String, dynamic> payload) {
    final data = payload['data'];
    final assetMap = data is Map && data['asset'] is Map ? data['asset'] : data;
    if (assetMap is! Map) {
      throw const ApiException('Format data aset dari server tidak dikenali.');
    }
    return GoldAsset.fromJson(Map<String, dynamic>.from(assetMap));
  }
}
