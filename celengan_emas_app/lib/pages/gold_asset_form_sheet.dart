import 'package:flutter/material.dart';

import '../models/gold_asset.dart';
import '../services/api_service.dart';
import 'common.dart';

/// Bottom sheet form untuk mencatat (Create) atau mengubah (Update) aset emas
/// dengan warna dan gaya komponen yang konsisten dengan tema aplikasi.
Future<bool?> showGoldAssetFormSheet(
  BuildContext context, {
  GoldAsset? initialAsset,
  double? initialWeight,
  double? initialPurchasePrice,
  required Future<void> Function(GoldAsset asset) onSubmit,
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
    ),
  );
}

class _GoldAssetFormSheet extends StatefulWidget {
  const _GoldAssetFormSheet({
    this.initialAsset,
    this.initialWeight,
    this.initialPurchasePrice,
    required this.onSubmit,
  });

  final GoldAsset? initialAsset;
  final double? initialWeight;
  final double? initialPurchasePrice;
  final Future<void> Function(GoldAsset asset) onSubmit;

  @override
  State<_GoldAssetFormSheet> createState() => _GoldAssetFormSheetState();
}

class _GoldAssetFormSheetState extends State<_GoldAssetFormSheet> {
  static const List<String> _categories = <String>[
    'Logam Mulia',
    'Perhiasan',
    'Tabungan',
  ];

  late final TextEditingController _nameController;
  late final TextEditingController _weightController;
  late final TextEditingController _piecesController;
  late final TextEditingController _priceController;
  late final TextEditingController _dateController;
  late final TextEditingController _locationController;
  late final TextEditingController _serialController;

  late String _category;
  bool _isSubmitting = false;
  String? _errorText;

  bool get _isEditing => widget.initialAsset != null;

  @override
  void initState() {
    super.initState();
    final asset = widget.initialAsset;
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
    _category = (asset != null && _categories.contains(asset.category))
        ? asset.category
        : _categories.first;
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
    super.dispose();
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

      await widget.onSubmit(asset);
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

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(fontSize: 12, color: CeColors.textMuted),
      hintStyle: const TextStyle(fontSize: 12, color: Color(0x80D0C5AF)),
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
                fontSize: 18,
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
                  style: const TextStyle(fontSize: 12, color: CeColors.red),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _nameController,
              style: const TextStyle(fontSize: 13, color: CeColors.text),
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
                  style: const TextStyle(
                    fontSize: 13,
                    color: CeColors.text,
                    fontFamily: 'PlusJakartaSans',
                  ),
                  items: _categories
                      .map(
                        (cat) => DropdownMenuItem<String>(
                          value: cat,
                          child: Text(cat),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _category = value);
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
                    style: const TextStyle(fontSize: 13, color: CeColors.text),
                    decoration: _inputDecoration('Berat (gram)', hint: '10'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _piecesController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 13, color: CeColors.text),
                    decoration: _inputDecoration('Keping', hint: '1'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 13, color: CeColors.text),
              decoration: _inputDecoration(
                'Harga Beli (Rp)',
                hint: '13200000',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dateController,
                    style: const TextStyle(fontSize: 13, color: CeColors.text),
                    decoration: _inputDecoration(
                      'Tanggal Beli (YYYY-MM-DD)',
                      hint: '2026-12-03',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _locationController,
                    style: const TextStyle(fontSize: 13, color: CeColors.text),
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
              style: const TextStyle(fontSize: 13, color: CeColors.text),
              decoration: _inputDecoration(
                'No. Seri (Opsional)',
                hint: 'LM-ANT-0012345',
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
                    fontSize: 14,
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
