import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/gold_asset.dart';
import '../services/api_service.dart';
import '../services/gold_asset_repository.dart';
import 'common.dart';

/// Bottom sheet form untuk mencatat (Create) atau mengubah (Update) aset emas
/// dengan warna dan gaya komponen yang konsisten dengan tema aplikasi.
Future<bool?> showGoldAssetFormSheet(
  BuildContext context, {
  GoldAsset? initialAsset,
  double? initialWeight,
  double? initialPurchasePrice,
  Future<void> Function(GoldAsset asset)? onSubmit,
  Future<void> Function(
    GoldAsset asset,
    GoldAssetCertificateInput? certificate,
  )? onSubmitWithCertificate,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: CeColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _GoldAssetFormSheet(
      initialAsset: initialAsset,
      initialWeight: initialWeight,
      initialPurchasePrice: initialPurchasePrice,
      onSubmit: onSubmit,
      onSubmitWithCertificate: onSubmitWithCertificate,
    ),
  );
}

class _GoldAssetFormSheet extends StatefulWidget {
  const _GoldAssetFormSheet({
    this.initialAsset,
    this.initialWeight,
    this.initialPurchasePrice,
    this.onSubmit,
    this.onSubmitWithCertificate,
  });

  final GoldAsset? initialAsset;
  final double? initialWeight;
  final double? initialPurchasePrice;
  final Future<void> Function(GoldAsset asset)? onSubmit;
  final Future<void> Function(
    GoldAsset asset,
    GoldAssetCertificateInput? certificate,
  )? onSubmitWithCertificate;

  @override
  State<_GoldAssetFormSheet> createState() => _GoldAssetFormSheetState();
}

class _GoldAssetFormSheetState extends State<_GoldAssetFormSheet> {
  static const Map<String, String> _brandImageUrls = <String, String>{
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

  late final TextEditingController _nameController;
  late final TextEditingController _weightController;
  late final TextEditingController _piecesController;
  late final TextEditingController _priceController;
  late final TextEditingController _dateController;
  late final TextEditingController _locationController;
  late final TextEditingController _serialController;
  late final TextEditingController _certSerialController;
  late final TextEditingController _certIssuerController;
  late final TextEditingController _certNotesController;

  late String _category;
  bool _includeCertificate = false;
  File? _certFile;
  String? _certFilename;
  bool _isSubmitting = false;
  String? _errorText;

  bool get _isEditing => widget.initialAsset != null;
  bool get _hasExistingCertificate => widget.initialAsset?.certificate != null;

  @override
  void initState() {
    super.initState();
    final asset = widget.initialAsset;
    final cert = asset?.certificate;
    final today = DateTime.now().toIso8601String().split('T').first;

    _nameController = TextEditingController(text: asset?.name ?? '');
    _weightController = TextEditingController(
      text: asset != null
          ? asset.weight.toString()
          : (widget.initialWeight != null ? widget.initialWeight.toString() : ''),
    );
    _piecesController = TextEditingController(
      text: asset != null ? asset.pieces.toString() : '1',
    );
    _priceController = TextEditingController(
      text: asset != null
          ? asset.purchasePrice.round().toString()
          : (widget.initialPurchasePrice != null
              ? widget.initialPurchasePrice!.round().toString()
              : ''),
    );
    _dateController = TextEditingController(
      text: asset?.purchaseDate ?? today,
    );
    _locationController = TextEditingController(text: asset?.location ?? '');
    _serialController = TextEditingController(text: asset?.serial ?? '');
    _certSerialController = TextEditingController(
      text: cert?.serialNumber ?? asset?.serial ?? '',
    );
    _certIssuerController = TextEditingController(
      text: cert?.issuer ?? (cert != null ? '' : kGoldCategories.first),
    );
    _certNotesController = TextEditingController(text: cert?.notes ?? '');
    _includeCertificate = cert != null;
    _category = (asset != null && kGoldCategories.contains(asset.category))
        ? asset.category
        : kGoldCategories.first;
    if (cert == null) {
      _certIssuerController.text = _category;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    _piecesController.dispose();
    _priceController.dispose();
    _dateController.dispose();
    _locationController.dispose();
    _serialController.dispose();
    _certSerialController.dispose();
    _certIssuerController.dispose();
    _certNotesController.dispose();
    super.dispose();
  }

  Future<void> _pickPurchaseDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(2000);
    final parsed = DateTime.tryParse(_dateController.text.trim());
    var initialDate = parsed ?? now;
    if (initialDate.isAfter(now)) {
      initialDate = now;
    } else if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: now,
      helpText: 'Pilih Tanggal Beli Emas',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: CeColors.gold,
            onPrimary: CeColors.goldDark,
            surface: CeColors.card,
            onSurface: CeColors.text,
          ),
          dialogTheme: const DialogThemeData(
            backgroundColor: CeColors.card,
          ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );

    if (picked == null || !mounted) {
      return;
    }

    final formatted =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      _dateController.text = formatted;
    });
  }

  Future<void> _pickCertificateFile() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );
      if (picked == null || picked.path == null || !mounted) return;
      setState(() {
        _certFile = File(picked.path!);
        _certFilename = picked.name;
        _errorText = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _errorText = 'Gagal memilih file sertifikat.');
      }
    }
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final weight = double.tryParse(
      _weightController.text.trim().replaceAll(',', '.'),
    );
    final pieces = int.tryParse(_piecesController.text.trim()) ?? 1;
    final price = double.tryParse(
      _priceController.text.trim().replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    final date = _dateController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorText = 'Nama aset emas wajib diisi.');
      return;
    }
    if (weight == null || weight <= 0) {
      setState(() => _errorText = 'Berat emas harus lebih dari 0 gram.');
      return;
    }
    if (pieces < 1) {
      setState(() => _errorText = 'Jumlah keping minimal 1.');
      return;
    }
    if (price == null || price < 0) {
      setState(() => _errorText = 'Harga beli wajib diisi dengan angka valid.');
      return;
    }

    if (_includeCertificate && !_hasExistingCertificate && _certFile == null) {
      setState(
        () => _errorText =
            'Pilih file sertifikat (PDF/JPG/PNG) atau nonaktifkan opsi sertifikat.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final location = _locationController.text.trim();
      final serial = _serialController.text.trim();
      final asset = GoldAsset(
        id: widget.initialAsset?.id,
        name: name,
        category: _category,
        weight: weight,
        pieces: pieces,
        purchasePrice: price,
        purchaseDate: date.isEmpty ? null : date,
        location: location.isEmpty ? null : location,
        serial: serial.isEmpty ? null : serial,
      );

      GoldAssetCertificateInput? certificateInput;
      if (_includeCertificate) {
        final certSerial = _certSerialController.text.trim();
        certificateInput = GoldAssetCertificateInput(
          serialNumber: certSerial.isNotEmpty
              ? certSerial
              : (serial.isNotEmpty ? serial : '-'),
          issuer: _certIssuerController.text.trim(),
          notes: _certNotesController.text.trim(),
          file: _certFile,
        );
      } else if (_hasExistingCertificate) {
        certificateInput = const GoldAssetCertificateInput(removeExisting: true);
      }

      if (widget.onSubmitWithCertificate != null) {
        await widget.onSubmitWithCertificate!(asset, certificateInput);
      } else if (widget.onSubmit != null) {
        await widget.onSubmit!(asset);
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (exception) {
      if (mounted) {
        setState(() => _errorText = exception.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorText = 'Gagal menyimpan data aset emas.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Widget _buildBrandItem(String category) {
    final imageUrl = _brandImageUrls[category];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: imageUrl != null
                ? Image.network(
                    imageUrl,
                    width: 56,
                    height: 56,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(
                        Icons.monetization_on_rounded,
                        size: 28,
                        color: CeColors.goldDark,
                      ),
                    ),
                  )
                : const SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(
                      Icons.monetization_on_rounded,
                      size: 28,
                      color: CeColors.goldDark,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            category,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(fontSize: 13, color: CeColors.textMuted),
      hintStyle: const TextStyle(fontSize: 13, color: Color(0x80D0C5AF)),
      filled: true,
      fillColor: CeColors.cardDeep,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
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
            Text(
              _isEditing ? 'Edit Aset Emas' : 'Catat Aset Emas',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: CeColors.text,
              ),
            ),
            const SizedBox(height: 14),
            if (_errorText != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0x26F87171),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(fontSize: 13, color: CeColors.red),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _nameController,
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: _inputDecoration(
                'Nama Aset',
                hint: 'Contoh: Antam CertiCard 10g',
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(10),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _category,
                  dropdownColor: CeColors.card,
                  isExpanded: true,
                  itemHeight: 74,
                  style: const TextStyle(
                    fontSize: 14,
                    color: CeColors.text,
                    fontFamily: 'PlusJakartaSans',
                  ),
                  items: kGoldCategories
                      .map(
                        (cat) => DropdownMenuItem<String>(
                          value: cat,
                          child: _buildBrandItem(cat),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        final previousCategory = _category;
                        _category = value;
                        final currentIssuer = _certIssuerController.text.trim();
                        if (currentIssuer.isEmpty ||
                            currentIssuer == previousCategory) {
                          _certIssuerController.text = value;
                        }
                      });
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _weightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 14, color: CeColors.text),
                    decoration: _inputDecoration('Berat (gram)', hint: '10'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _piecesController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 14, color: CeColors.text),
                    decoration: _inputDecoration('Keping', hint: '1'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: _inputDecoration(
                'Harga Beli (Rp)',
                hint: '13200000',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _dateController,
                    readOnly: true,
                    onTap: _isSubmitting ? null : _pickPurchaseDate,
                    style: const TextStyle(fontSize: 14, color: CeColors.text),
                    decoration: _inputDecoration(
                      'Tanggal Beli (YYYY-MM-DD)',
                      hint: '2026-12-03',
                    ).copyWith(
                      suffixIcon: const Icon(
                        Icons.calendar_today_rounded,
                        size: 20,
                        color: CeColors.gold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _locationController,
                    style: const TextStyle(fontSize: 14, color: CeColors.text),
                    decoration: _inputDecoration(
                      'Lokasi Simpan',
                      hint: 'Brankas Toko',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _serialController,
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: _inputDecoration(
                'No. Seri (Opsional)',
                hint: 'LM-ANT-0012345',
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    value: _includeCertificate,
                    activeThumbColor: CeColors.gold,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    title: const Text(
                      'Sertakan Sertifikat Emas (Opsional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: CeColors.text,
                      ),
                    ),
                    subtitle: Text(
                      _hasExistingCertificate
                          ? 'Sertifikat tertaut: ${widget.initialAsset!.certificate!.originalFilename}'
                          : 'Simpan PDF/Foto sertifikat bersama aset',
                      style: const TextStyle(
                        fontSize: 11,
                        color: CeColors.textMuted,
                      ),
                    ),
                    onChanged: _isSubmitting
                        ? null
                        : (val) => setState(() {
                              _includeCertificate = val;
                              if (val &&
                                  _certIssuerController.text.trim().isEmpty) {
                                _certIssuerController.text = _category;
                              }
                            }),
                  ),
                  if (_includeCertificate)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(
                        children: [
                          TextField(
                            controller: _certSerialController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: CeColors.text,
                            ),
                            decoration: _inputDecoration(
                              'Nomor Seri Sertifikat',
                              hint: 'LM-ANT-0012345',
                            ).copyWith(fillColor: CeColors.card),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _certIssuerController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: CeColors.text,
                            ),
                            decoration: _inputDecoration(
                              'Penerbit (Opsional)',
                              hint: 'PT Antam Tbk / UBS',
                            ).copyWith(fillColor: CeColors.card),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _certNotesController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: CeColors.text,
                            ),
                            decoration: _inputDecoration(
                              'Catatan Sertifikat (Opsional)',
                              hint: 'Keterangan tambahan',
                            ).copyWith(fillColor: CeColors.card),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed:
                                  _isSubmitting ? null : _pickCertificateFile,
                              icon: const Icon(
                                Icons.upload_file,
                                color: CeColors.gold,
                                size: 18,
                              ),
                              label: Text(
                                _certFilename ??
                                    (_hasExistingCertificate
                                        ? 'Ganti File (${widget.initialAsset!.certificate!.originalFilename})'
                                        : 'Unggah Sertifikat (PDF/JPG/PNG)'),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: CeColors.text,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: CeColors.card,
                                side: BorderSide(
                                  color: CeColors.gold.withValues(alpha: 0.35),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: CeColors.gold,
                  foregroundColor: CeColors.goldDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _isSubmitting
                      ? 'Menyimpan...'
                      : (_isEditing ? 'Simpan Perubahan' : 'Simpan Aset Emas'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
