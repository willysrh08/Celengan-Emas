import 'dart:io';

import '../models/gold_asset.dart';
import 'api_service.dart';

/// Data lampiran sertifikat opsional saat mencatat atau mengedit aset emas.
class GoldAssetCertificateInput {
  const GoldAssetCertificateInput({
    this.serialNumber,
    this.issuer,
    this.notes,
    this.file,
    this.removeExisting = false,
  });

  final String? serialNumber;
  final String? issuer;
  final String? notes;
  final File? file;
  final bool removeExisting;
}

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

  Future<GoldAsset> createAsset(
    GoldAsset asset, {
    GoldAssetCertificateInput? certificate,
  }) async {
    if (certificate?.file != null) {
      final fields = _assetFields(asset, certificate: certificate);
      final payload = await ApiService.sendMultipart(
        '/gold-assets',
        fields: fields,
        fileField: 'certificate_file',
        file: certificate!.file,
      );
      return _extractAsset(payload);
    }

    final payload = await ApiService.postJson('/gold-assets', asset.toJson());
    return _extractAsset(payload);
  }

  Future<GoldAsset> updateAsset(
    GoldAsset asset, {
    GoldAssetCertificateInput? certificate,
  }) async {
    if (asset.id == null) {
      throw const ApiException('ID aset tidak ditemukan untuk diperbarui.');
    }

    if (certificate?.file != null) {
      final fields = _assetFields(asset, certificate: certificate)
        ..['_method'] = 'PUT';
      final payload = await ApiService.sendMultipart(
        '/gold-assets/${asset.id}',
        fields: fields,
        fileField: 'certificate_file',
        file: certificate!.file,
      );
      return _extractAsset(payload);
    }

    final body = asset.toJson();
    if (certificate != null) {
      if (certificate.removeExisting) {
        body['remove_certificate'] = true;
      } else {
        if (certificate.serialNumber != null &&
            certificate.serialNumber!.trim().isNotEmpty) {
          body['certificate_serial_number'] = certificate.serialNumber!.trim();
        }
        body['certificate_issuer'] =
            certificate.issuer != null && certificate.issuer!.trim().isNotEmpty
                ? certificate.issuer!.trim()
                : null;
        body['certificate_notes'] =
            certificate.notes != null && certificate.notes!.trim().isNotEmpty
                ? certificate.notes!.trim()
                : null;
      }
    }

    final payload = await ApiService.putJson(
      '/gold-assets/${asset.id}',
      body,
    );
    return _extractAsset(payload);
  }

  Future<void> deleteAsset(int assetId) async {
    await ApiService.deleteJson('/gold-assets/$assetId');
  }

  Map<String, String> _assetFields(
    GoldAsset asset, {
    GoldAssetCertificateInput? certificate,
  }) {
    final fields = <String, String>{
      'name': asset.name,
      'category': asset.category,
      'weight': asset.weight.toString(),
      'pieces': asset.pieces.toString(),
      'purchase_price': asset.purchasePrice.toString(),
      if (asset.purchaseDate != null && asset.purchaseDate!.isNotEmpty)
        'purchase_date': asset.purchaseDate!,
      if (asset.location != null && asset.location!.isNotEmpty)
        'location': asset.location!,
      if (asset.serial != null && asset.serial!.isNotEmpty)
        'serial': asset.serial!,
    };

    if (certificate != null) {
      if (certificate.serialNumber != null &&
          certificate.serialNumber!.trim().isNotEmpty) {
        fields['certificate_serial_number'] = certificate.serialNumber!.trim();
      }
      if (certificate.issuer != null && certificate.issuer!.trim().isNotEmpty) {
        fields['certificate_issuer'] = certificate.issuer!.trim();
      }
      if (certificate.notes != null && certificate.notes!.trim().isNotEmpty) {
        fields['certificate_notes'] = certificate.notes!.trim();
      }
    }

    return fields;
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
