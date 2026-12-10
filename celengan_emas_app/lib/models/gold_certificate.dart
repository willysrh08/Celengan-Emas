/// Model sertifikat emas milik pengguna (mandiri atau tertaut ke aset).
class GoldCertificate {
  const GoldCertificate({
    required this.id,
    this.goldAssetId,
    this.goldAssetName,
    required this.title,
    this.issuer,
    required this.serialNumber,
    this.weight,
    this.notes,
    this.fileUrl,
    required this.fileType,
    required this.originalFilename,
    this.createdAt,
  });

  final int id;
  final int? goldAssetId;
  final String? goldAssetName;
  final String title;
  final String? issuer;
  final String serialNumber;
  final double? weight;
  final String? notes;
  final String? fileUrl;
  final String fileType;
  final String originalFilename;
  final String? createdAt;

  bool get isPdf => fileType.toLowerCase() == 'pdf';
  bool get isImage => !isPdf;
  String get displayIssuer =>
      (issuer == null || issuer!.trim().isEmpty) ? '-' : issuer!;

  factory GoldCertificate.fromJson(Map<String, dynamic> json) {
    final rawAsset = json['gold_asset'];
    final assetName =
        rawAsset is Map ? rawAsset['name'] as String? : null;

    return GoldCertificate(
      id: (json['id'] as num?)?.toInt() ?? 0,
      goldAssetId: (json['gold_asset_id'] as num?)?.toInt(),
      goldAssetName: assetName,
      title: (json['title'] ?? '') as String,
      issuer: json['issuer'] as String?,
      serialNumber: (json['serial_number'] ?? '') as String,
      weight: (json['weight'] as num?)?.toDouble(),
      notes: json['notes'] as String?,
      fileUrl: json['file_url'] as String?,
      fileType: (json['file_type'] ?? 'image') as String,
      originalFilename: (json['original_filename'] ?? '') as String,
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'gold_asset_id': goldAssetId,
      'title': title,
      'issuer': issuer,
      'serial_number': serialNumber,
      'weight': weight,
      'notes': notes,
      'file_url': fileUrl,
      'file_type': fileType,
      'original_filename': originalFilename,
      'created_at': createdAt,
    };
  }
}
