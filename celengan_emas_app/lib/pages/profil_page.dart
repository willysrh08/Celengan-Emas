import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/gold_asset.dart';
import '../services/api_service.dart';
import 'auth/welcome_page.dart';
import 'common.dart';
import 'edit_profil_sheet.dart';

/// Tab "Profil / Akun": data akun dari server, ringkasan, menu, dan tombol Keluar.
class ProfilPage extends StatefulWidget {
  const ProfilPage({
    super.key,
    this.assets = const <GoldAsset>[],
    this.onProfileUpdated,
  });

  final List<GoldAsset> assets;
  final ValueChanged<Map<String, dynamic>>? onProfileUpdated;

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  late Future<Map<String, dynamic>> _user = ApiService.getUser();

  Future<void> _openEditProfil(Map<String, dynamic> user) async {
    final updatedUser = await showEditProfilSheet(context, user: user);
    if (updatedUser == null || !mounted) return;

    setState(() {
      _user = Future<Map<String, dynamic>>.value(updatedUser);
    });
    widget.onProfileUpdated?.call(updatedUser);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Profil berhasil diperbarui.',
            style: TextStyle(color: CeColors.text, fontSize: 12),
          ),
          backgroundColor: CeColors.cardHigh,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CeColors.card,
        title: const Text('Keluar dari akun?', style: TextStyle(fontSize: 16, color: CeColors.text)),
        content: const Text('Kamu perlu memasukkan email dan PIN lagi untuk masuk.', style: TextStyle(fontSize: 13, color: CeColors.textMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal', style: TextStyle(color: CeColors.textMuted))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Keluar', style: TextStyle(color: CeColors.red))),
        ],
      ),
    );
    if (ok != true) return;
    await ApiService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomePage()),
      (_) => false,
    );
  }

  Future<void> _showDeleteAccountSheet() async {
    final deletedMessage = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _DeleteAccountSheet(),
    );

    if (deletedMessage == null || !mounted) return;
    await ApiService.clearToken();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomePage()),
      (_) => false,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            deletedMessage,
            style: const TextStyle(color: CeColors.text, fontSize: 12),
          ),
          backgroundColor: CeColors.cardHigh,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final totalWeight = widget.assets.fold<double>(0, (s, a) => s + a.weight);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CePageHeader(title: 'Profil / Akun'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: FutureBuilder<Map<String, dynamic>>(
                future: _user,
                builder: (context, snap) {
                  final loading = snap.connectionState != ConnectionState.done;
                  final name = (snap.data?['name'] as String?) ?? (loading ? 'Memuat...' : 'Pengguna');
                  final email = (snap.data?['email'] as String?) ?? (snap.hasError ? '${snap.error}' : '');
                  final avatarUrl = snap.data?['avatar_url'] as String?;
                  final hasAvatar = avatarUrl != null && avatarUrl.trim().isNotEmpty;
                  final initial = name.isNotEmpty && !loading ? name[0].toUpperCase() : '?';

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: CeColors.card, borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: CeColors.gold,
                          backgroundImage: hasAvatar ? NetworkImage(avatarUrl) : null,
                          child: hasAvatar
                              ? null
                              : Text(initial, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: CeColors.goldDark)),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: CeColors.text)),
                              const SizedBox(height: 2),
                              Text(
                                email,
                                style: TextStyle(fontSize: 12, color: snap.hasError ? CeColors.red : CeColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        if (snap.hasError)
                          IconButton(
                            onPressed: () => setState(() => _user = ApiService.getUser()),
                            icon: const Icon(Icons.refresh, color: CeColors.gold),
                          )
                        else
                          TextButton(
                            onPressed: snap.data == null ? null : () => _openEditProfil(snap.data!),
                            child: const Text('Edit', style: TextStyle(fontSize: 12, color: CeColors.gold)),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(child: _Stat('Total Aset', '${widget.assets.length}')),
                  const SizedBox(width: 10),
                  Expanded(child: _Stat('Total Berat', '${formatGram(totalWeight)} gr')),
                  const SizedBox(width: 10),
                  const Expanded(child: _Stat('Target', '50%')),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Material(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final m in const [
                      [Icons.flag_outlined, 'Target Tabungan'],
                      [Icons.folder_copy_outlined, 'Brankas Dokumen'],
                      [Icons.lock_outline, 'Ubah PIN Keamanan'],
                      [Icons.notifications_outlined, 'Notifikasi Harga Emas'],
                      [Icons.help_outline, 'Pusat Bantuan'],
                      [Icons.info_outline, 'Tentang Aplikasi'],
                    ])
                      ListTile(
                        leading: Icon(m[0] as IconData, color: CeColors.gold, size: 20),
                        title: Text(m[1] as String, style: const TextStyle(fontSize: 13, color: CeColors.text)),
                        trailing: const Icon(Icons.chevron_right, color: CeColors.textMuted, size: 20),
                        onTap: () => showSegeraHadir(context, m[1] as String),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Keluar', style: TextStyle(fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0x26F87171),
                    foregroundColor: CeColors.red,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: _showDeleteAccountSheet,
                  icon: const Icon(Icons.delete_forever_outlined, size: 18),
                  label: const Text('Hapus Akun', style: TextStyle(fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CeColors.red,
                    side: BorderSide(color: CeColors.red.withValues(alpha: 0.4)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Center(child: Text('Celengan Emas v1.0.0', style: TextStyle(fontSize: 10, color: Color(0x99D0C5AF)))),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(color: CeColors.card, borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: CeColors.gold)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 10, color: CeColors.textMuted)),
        ],
      ),
    );
  }
}

class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final TextEditingController _pinController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _pinController.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _errorText = 'PIN keamanan harus 4 digit angka.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final message = await ApiService.deleteAccount(pin: pin);
      if (!mounted) return;
      Navigator.of(context).pop(message);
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
          _errorText = 'Gagal menghapus akun. Silakan coba lagi.';
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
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
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: CeColors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: CeColors.red,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Hapus Akun Permanen',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: CeColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Seluruh data tabungan emas, riwayat transaksi, dan portofolio Anda akan dihapus secara permanen dan tidak dapat dipulihkan.',
            style: TextStyle(fontSize: 12, color: CeColors.textMuted, height: 1.45),
          ),
          const SizedBox(height: 16),
          const Text(
            'Masukkan PIN Keamanan (4-Digit)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: CeColors.text,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _pinController,
            obscureText: true,
            enabled: !_isSubmitting,
            keyboardType: TextInputType.number,
            maxLength: 4,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 8,
              color: CeColors.text,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••',
              hintStyle: TextStyle(color: Colors.grey[600], letterSpacing: 8),
              filled: true,
              fillColor: CeColors.cardDeep,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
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
            const SizedBox(height: 8),
            Text(
              _errorText!,
              style: const TextStyle(fontSize: 12, color: CeColors.red),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: CeColors.textMuted,
                      side: const BorderSide(color: CeColors.cardHigh),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CeColors.red,
                      foregroundColor: Colors.white,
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
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Hapus Akun Saya',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
