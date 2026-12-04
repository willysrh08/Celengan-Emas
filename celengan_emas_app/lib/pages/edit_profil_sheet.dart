import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';
import 'common.dart';

/// Menampilkan BottomSheet untuk mengubah Nama, No. HP, dan Foto Profil pengguna.
Future<Map<String, dynamic>?> showEditProfilSheet(
  BuildContext context, {
  required Map<String, dynamic> user,
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: CeColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _EditProfilSheet(user: user),
  );
}

class _EditProfilSheet extends StatefulWidget {
  const _EditProfilSheet({required this.user});

  final Map<String, dynamic> user;

  @override
  State<_EditProfilSheet> createState() => _EditProfilSheetState();
}

class _EditProfilSheetState extends State<_EditProfilSheet> {
  final ImagePicker _picker = ImagePicker();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  File? _pickedImage;
  bool _avatarRemoved = false;
  bool _isSubmitting = false;
  String? _errorText;

  String? get _initialAvatarUrl {
    final raw = widget.user['avatar_url'];
    return (raw is String && raw.trim().isNotEmpty) ? raw.trim() : null;
  }

  bool get _hasVisibleAvatar =>
      _pickedImage != null || (!_avatarRemoved && _initialAvatarUrl != null);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: (widget.user['name'] as String?) ?? '',
    );
    _phoneController = TextEditingController(
      text: (widget.user['phone'] as String?) ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _pickedImage = File(picked.path);
        _avatarRemoved = false;
        _errorText = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _errorText = 'Gagal memilih gambar.');
      }
    }
  }

  Future<void> _showAvatarOptions() async {
    if (_isSubmitting) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: CeColors.gold),
              title: const Text(
                'Ambil dari Galeri',
                style: TextStyle(fontSize: 14, color: CeColors.text),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: CeColors.gold),
              title: const Text(
                'Buka Kamera',
                style: TextStyle(fontSize: 14, color: CeColors.text),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            if (_hasVisibleAvatar)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: CeColors.red),
                title: const Text(
                  'Hapus Foto Profil',
                  style: TextStyle(fontSize: 14, color: CeColors.red),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _pickedImage = null;
                    _avatarRemoved = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorText = 'Nama lengkap wajib diisi.');
      return;
    }

    if (phone.isNotEmpty) {
      final normalized = ApiService.normalizePhone(phone);
      if (normalized.length < 10 || normalized.length > 15) {
        setState(
          () => _errorText = 'Nomor WhatsApp tidak valid. Gunakan 10–15 digit angka.',
        );
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      var updatedUser = await ApiService.updateProfile(
        name: name,
        phone: phone.isEmpty ? null : phone,
      );

      if (_pickedImage != null) {
        updatedUser = await ApiService.uploadAvatar(_pickedImage!);
      } else if (_avatarRemoved && _initialAvatarUrl != null) {
        updatedUser = await ApiService.deleteAvatar();
      }

      if (!mounted) return;
      Navigator.of(context).pop(updatedUser);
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
          _errorText = 'Gagal memperbarui profil. Silakan coba lagi.';
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final currentName = _nameController.text.trim();
    final initial = currentName.isNotEmpty ? currentName[0].toUpperCase() : '?';

    ImageProvider? avatarImage;
    if (_pickedImage != null) {
      avatarImage = FileImage(_pickedImage!);
    } else if (!_avatarRemoved && _initialAvatarUrl != null) {
      avatarImage = NetworkImage(_initialAvatarUrl!);
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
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
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Edit Profil',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: CeColors.text,
                  ),
                ),
                IconButton(
                  onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: CeColors.textMuted, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: GestureDetector(
                onTap: _showAvatarOptions,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: CeColors.gold,
                      backgroundImage: avatarImage,
                      child: avatarImage == null
                          ? Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: CeColors.goldDark,
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: CeColors.cardHigh,
                          shape: BoxShape.circle,
                          border: Border.all(color: CeColors.card, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          size: 14,
                          color: CeColors.gold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Nama Lengkap',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: CeColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              enabled: !_isSubmitting,
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: InputDecoration(
                hintText: 'Masukkan nama lengkap',
                hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
                filled: true,
                fillColor: CeColors.cardDeep,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: CeColors.gold, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Nomor Telepon / WhatsApp',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: CeColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phoneController,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontSize: 14, color: CeColors.text),
              decoration: InputDecoration(
                hintText: 'Contoh: 081234567890',
                hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
                filled: true,
                fillColor: CeColors.cardDeep,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: CeColors.gold, width: 1.5),
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: const TextStyle(fontSize: 12, color: CeColors.red),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: CeColors.gold,
                  foregroundColor: CeColors.goldDark,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: CeColors.goldDark,
                        ),
                      )
                    : const Text(
                        'Simpan Perubahan',
                        style: TextStyle(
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
