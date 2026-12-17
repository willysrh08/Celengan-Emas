import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/gold_asset.dart';
import '../models/gold_certificate.dart';
import '../services/api_service.dart';
import '../widgets/gold_brand_image.dart';
import 'common.dart';

/// Halaman Manajemen "Simpan Sertifikat" dengan fitur Full CRUD & Upload File.
class SimpanSertifikatPage extends StatefulWidget {
  const SimpanSertifikatPage({
    super.key,
    this.assets = const <GoldAsset>[],
    this.onCertificatesChanged,
  });

  final List<GoldAsset> assets;
  final VoidCallback? onCertificatesChanged;

  @override
  State<SimpanSertifikatPage> createState() => _SimpanSertifikatPageState();
}

class _SimpanSertifikatPageState extends State<SimpanSertifikatPage> {
  final TextEditingController _searchController = TextEditingController();
  List<GoldCertificate> _certificates = const <GoldCertificate>[];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCertificates();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCertificates([String? searchOverride]) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await ApiService.fetchCertificates(
        search: searchOverride ?? _searchController.text,
      );
      if (!mounted) return;
      setState(() {
        _certificates = list;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat daftar sertifikat.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openCreateSheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CertificateFormSheet(assets: widget.assets),
    );
    if (saved == true && mounted) {
      await _loadCertificates();
      widget.onCertificatesChanged?.call();
      if (!mounted) return;
      _showSnack('Sertifikat berhasil disimpan.');
    }
  }

  Future<void> _openEditSheet(GoldCertificate certificate) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CertificateFormSheet(
        assets: widget.assets,
        initialCertificate: certificate,
      ),
    );
    if (updated == true && mounted) {
      await _loadCertificates();
      widget.onCertificatesChanged?.call();
      if (!mounted) return;
      _showSnack('Sertifikat berhasil diperbarui.');
    }
  }

  Future<void> _confirmDelete(GoldCertificate certificate) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CeColors.card,
        title: const Text(
          'Hapus sertifikat?',
          style: TextStyle(fontSize: 17, color: CeColors.text),
        ),
        content: Text(
          'Sertifikat "${certificate.title}" beserta file lampirannya akan dihapus permanen.',
          style: const TextStyle(fontSize: 14, color: CeColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: CeColors.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: CeColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ApiService.deleteCertificate(certificate.id);
      if (!mounted) return;
      await _loadCertificates();
      widget.onCertificatesChanged?.call();
      if (!mounted) return;
      _showSnack('Sertifikat berhasil dihapus.');
    } on ApiException catch (e) {
      if (mounted) _showSnack(e.message);
    } catch (_) {
      if (mounted) _showSnack('Gagal menghapus sertifikat.');
    }
  }

  Future<void> _previewCertificate(GoldCertificate certificate) async {
    final rawUrl = certificate.fileUrl;
    if (rawUrl == null || rawUrl.trim().isEmpty) {
      _showSnack('URL file sertifikat tidak tersedia.');
      return;
    }

    if (certificate.isPdf) {
      final uri = Uri.tryParse(rawUrl);
      if (uri == null ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          _showSnack('Tidak dapat membuka file PDF.');
        }
      }
      return;
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: CeColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      certificate.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: CeColors.text,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, color: CeColors.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: InteractiveViewer(
                    child: Image.network(
                      rawUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Gagal memuat pratinjau gambar.',
                          style: TextStyle(color: CeColors.red, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    final uri = Uri.tryParse(rawUrl);
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  icon: const Icon(Icons.open_in_new, size: 16, color: CeColors.gold),
                  label: const Text(
                    'Buka di Browser',
                    style: TextStyle(color: CeColors.gold, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(color: CeColors.text, fontSize: 13),
          ),
          backgroundColor: CeColors.cardHigh,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CeColors.surface,
      appBar: AppBar(
        backgroundColor: CeColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: CeColors.gold),
        title: const Text(
          'Simpan Sertifikat',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: CeColors.text,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateSheet,
        backgroundColor: CeColors.gold,
        foregroundColor: CeColors.goldDark,
        icon: const Icon(Icons.add),
        label: const Text(
          'Simpan Sertifikat',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: TextField(
                controller: _searchController,
                onChanged: _loadCertificates,
                style: const TextStyle(fontSize: 14, color: CeColors.text),
                decoration: InputDecoration(
                  hintText: 'Cari judul atau nomor seri sertifikat...',
                  hintStyle: const TextStyle(
                    fontSize: 14,
                    color: Color(0x99D0C5AF),
                  ),
                  prefixIcon:
                      const Icon(Icons.search, color: CeColors.textMuted, size: 20),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear,
                            color: CeColors.textMuted,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _loadCertificates('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: CeColors.card,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: CeColors.gold),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: CeColors.textMuted,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => _loadCertificates(),
                                child: const Text(
                                  'Coba Lagi',
                                  style: TextStyle(color: CeColors.gold),
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: CeColors.gold,
                          onRefresh: () => _loadCertificates(),
                          child: _certificates.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: const [
                                    SizedBox(height: 120),
                                    Icon(
                                      Icons.verified_user_outlined,
                                      size: 48,
                                      color: CeColors.textMuted,
                                    ),
                                    SizedBox(height: 12),
                                    Center(
                                      child: Text(
                                        'Belum ada sertifikat tersimpan.',
                                        style: TextStyle(
                                          color: CeColors.textMuted,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    4,
                                    20,
                                    96,
                                  ),
                                  itemCount: _certificates.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (_, index) =>
                                      _buildCertificateCard(
                                    _certificates[index],
                                  ),
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  String? _resolveCertificateBrand(GoldCertificate cert) {
    if (cert.goldAssetId != null) {
      for (final asset in widget.assets) {
        if (asset.id == cert.goldAssetId) {
          return asset.category;
        }
      }
    }
    return resolveGoldBrandKey(cert.issuer) ??
        resolveGoldBrandKey(cert.goldAssetName) ??
        resolveGoldBrandKey(cert.title);
  }

  Widget _buildCertificateCard(GoldCertificate cert) {
    final resolvedBrand = _resolveCertificateBrand(cert);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CeColors.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (resolvedBrand != null)
                GoldBrandImage(
                  brand: resolvedBrand,
                  size: 52,
                  borderRadius: 10,
                  padding: 4,
                )
              else
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: CeColors.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    cert.isPdf
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                    color: CeColors.gold,
                    size: 22,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cert.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: CeColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'No. Seri: ${cert.serialNumber}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: CeColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: CeColors.cardDeep,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  cert.isPdf ? 'PDF' : 'GAMBAR',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: CeColors.gold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (cert.issuer != null && cert.issuer!.trim().isNotEmpty)
                _InfoBadge(
                  icon: Icons.business_outlined,
                  label: cert.issuer!,
                ),
              if (cert.weight != null)
                _InfoBadge(
                  icon: Icons.scale_outlined,
                  label: '${formatGram(cert.weight!)} gr',
                ),
              if (cert.goldAssetName != null)
                _InfoBadge(
                  icon: Icons.link,
                  label: cert.goldAssetName!,
                  accentColor: CeColors.green,
                ),
            ],
          ),
          if (cert.notes != null && cert.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              cert.notes!,
              style: const TextStyle(fontSize: 12, color: CeColors.textMuted),
            ),
          ],
          const SizedBox(height: 10),
          const Divider(color: CeColors.cardHigh, height: 1),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => _previewCertificate(cert),
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 16,
                  color: CeColors.gold,
                ),
                label: const Text(
                  'Pratinjau',
                  style: TextStyle(fontSize: 12, color: CeColors.gold),
                ),
              ),
              TextButton.icon(
                onPressed: () => _openEditSheet(cert),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: CeColors.text,
                ),
                label: const Text(
                  'Edit',
                  style: TextStyle(fontSize: 12, color: CeColors.text),
                ),
              ),
              TextButton.icon(
                onPressed: () => _confirmDelete(cert),
                icon: const Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: CeColors.red,
                ),
                label: const Text(
                  'Hapus',
                  style: TextStyle(fontSize: 12, color: CeColors.red),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.icon,
    required this.label,
    this.accentColor = CeColors.textMuted,
  });

  final IconData icon;
  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: CeColors.cardDeep,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: accentColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: accentColor),
          ),
        ],
      ),
    );
  }
}

class _CertificateFormSheet extends StatefulWidget {
  const _CertificateFormSheet({
    required this.assets,
    this.initialCertificate,
  });

  final List<GoldAsset> assets;
  final GoldCertificate? initialCertificate;

  @override
  State<_CertificateFormSheet> createState() => _CertificateFormSheetState();
}

class _CertificateFormSheetState extends State<_CertificateFormSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _issuerController;
  late final TextEditingController _serialController;
  late final TextEditingController _weightController;
  late final TextEditingController _notesController;

  int? _selectedAssetId;
  String? _selectedIssuerOption;
  File? _pickedFile;
  String? _pickedFilename;
  bool _isSubmitting = false;
  String? _errorText;

  static const String _otherIssuerOption = 'Lainnya';

  bool get _isEditing => widget.initialCertificate != null;

  @override
  void initState() {
    super.initState();
    final cert = widget.initialCertificate;
    final initialIssuer = cert?.issuer?.trim() ?? '';
    _titleController = TextEditingController(text: cert?.title ?? '');
    _issuerController = TextEditingController(text: initialIssuer);
    _serialController = TextEditingController(text: cert?.serialNumber ?? '');
    _weightController = TextEditingController(
      text: cert?.weight != null ? cert!.weight.toString() : '',
    );
    _notesController = TextEditingController(text: cert?.notes ?? '');

    if (initialIssuer.isEmpty) {
      _selectedIssuerOption = null;
    } else if (kGoldCategories.contains(initialIssuer)) {
      _selectedIssuerOption = initialIssuer;
    } else {
      _selectedIssuerOption = _otherIssuerOption;
    }

    final validAssetIds = widget.assets.map((a) => a.id).whereType<int>().toSet();
    _selectedAssetId = (cert?.goldAssetId != null && validAssetIds.contains(cert!.goldAssetId))
        ? cert.goldAssetId
        : null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _issuerController.dispose();
    _serialController.dispose();
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );
      if (file == null || file.path == null || !mounted) return;
      setState(() {
        _pickedFile = File(file.path!);
        _pickedFilename = file.name;
        _errorText = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _errorText = 'Gagal memilih file sertifikat.');
      }
    }
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final serial = _serialController.text.trim();
    final issuer = _selectedIssuerOption == null
        ? ''
        : (_selectedIssuerOption == _otherIssuerOption
            ? _issuerController.text.trim()
            : _selectedIssuerOption!);
    final notes = _notesController.text.trim();
    final rawWeight = _weightController.text.trim().replaceAll(',', '.');
    final weight = rawWeight.isEmpty ? null : double.tryParse(rawWeight);

    if (title.isEmpty) {
      setState(() => _errorText = 'Judul sertifikat wajib diisi.');
      return;
    }
    if (serial.isEmpty) {
      setState(() => _errorText = 'Nomor seri sertifikat wajib diisi.');
      return;
    }
    if (rawWeight.isNotEmpty && (weight == null || weight <= 0)) {
      setState(() => _errorText = 'Berat emas harus lebih dari 0 gram.');
      return;
    }
    if (!_isEditing && _pickedFile == null) {
      setState(() => _errorText = 'File sertifikat (PDF/JPG/PNG) wajib dipilih.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      if (_isEditing) {
        await ApiService.updateCertificate(
          id: widget.initialCertificate!.id,
          title: title,
          issuer: issuer,
          serialNumber: serial,
          weight: weight,
          notes: notes,
          goldAssetId: _selectedAssetId,
          file: _pickedFile,
        );
      } else {
        await ApiService.createCertificate(
          title: title,
          issuer: issuer,
          serialNumber: serial,
          weight: weight,
          notes: notes,
          goldAssetId: _selectedAssetId,
          file: _pickedFile!,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.message;
          _isSubmitting = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = 'Gagal menyimpan sertifikat.';
          _isSubmitting = false;
        });
      }
    }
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
    final availableAssets =
        widget.assets.where((a) => a.id != null).toList();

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
              _isEditing ? 'Edit Sertifikat Emas' : 'Simpan Sertifikat Emas',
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
              controller: _titleController,
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: _inputDecoration(
                'Judul Sertifikat',
                hint: 'Contoh: Sertifikat Antam 10g',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _serialController,
                    style: const TextStyle(fontSize: 14, color: CeColors.text),
                    decoration: _inputDecoration(
                      'Nomor Seri',
                      hint: 'LM-ANT-001234',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _weightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 14, color: CeColors.text),
                    decoration: _inputDecoration(
                      'Berat (gram, opsional)',
                      hint: '10',
                    ),
                  ),
                ),
              ],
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
                child: DropdownButton<String?>(
                  value: _selectedIssuerOption,
                  dropdownColor: CeColors.card,
                  isExpanded: true,
                  style: const TextStyle(
                    fontSize: 14,
                    color: CeColors.text,
                    fontFamily: 'PlusJakartaSans',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Pilih Penerbit Sertifikat (Opsional)'),
                    ),
                    for (final brand in kGoldCategories)
                      DropdownMenuItem<String?>(
                        value: brand,
                        child: Text(brand, overflow: TextOverflow.ellipsis),
                      ),
                    const DropdownMenuItem<String?>(
                      value: _otherIssuerOption,
                      child: Text('Lainnya'),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedIssuerOption = value;
                      if (value != null && value != _otherIssuerOption) {
                        _issuerController.text = value;
                      } else if (value == null) {
                        _issuerController.clear();
                      }
                    });
                  },
                ),
              ),
            ),
            if (_selectedIssuerOption == _otherIssuerOption) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _issuerController,
                style: const TextStyle(fontSize: 14, color: CeColors.text),
                decoration: _inputDecoration(
                  'Nama Penerbit Lainnya',
                  hint: 'Masukkan nama penerbit sertifikat',
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (availableAssets.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: CeColors.cardDeep,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int?>(
                    value: _selectedAssetId,
                    dropdownColor: CeColors.card,
                    isExpanded: true,
                    style: const TextStyle(
                      fontSize: 14,
                      color: CeColors.text,
                      fontFamily: 'PlusJakartaSans',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Tidak tertaut ke aset emas'),
                      ),
                      for (final asset in availableAssets)
                        DropdownMenuItem<int?>(
                          value: asset.id,
                          child: Text(
                            '${asset.name} (${formatGram(asset.weight)} gr)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() => _selectedAssetId = value),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _notesController,
              maxLines: 2,
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: _inputDecoration(
                'Catatan (Opsional)',
                hint: 'Lokasi fisik atau keterangan sertifikat',
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isSubmitting ? null : _pickFile,
                icon: const Icon(
                  Icons.upload_file,
                  color: CeColors.gold,
                  size: 18,
                ),
                label: Text(
                  _pickedFilename ??
                      (_isEditing
                          ? 'Ganti File (${widget.initialCertificate!.originalFilename})'
                          : 'Pilih File Sertifikat (PDF/JPG/PNG, maks 5MB)'),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: CeColors.text),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: CeColors.cardDeep,
                  side: BorderSide(
                    color: CeColors.gold.withValues(alpha: 0.35),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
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
                      : (_isEditing ? 'Simpan Perubahan' : 'Simpan Sertifikat'),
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
