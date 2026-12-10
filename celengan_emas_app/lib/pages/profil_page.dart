import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/gold_asset.dart';
import '../services/api_service.dart';
import 'auth/welcome_page.dart';
import 'common.dart';
import 'edit_profil_sheet.dart';
import 'simpan_sertifikat_page.dart';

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
  late Future<Map<String, dynamic>> _user;
  bool _isUpdatingNotification = false;

  @override
  void initState() {
    super.initState();
    _user = ApiService.getUser();
  }

  void _showSnack(String message) {
    if (!mounted) return;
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

  Future<void> _openTargetSheet(double currentTarget) async {
    final updatedUser = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _TargetTabunganSheet(initialTarget: currentTarget),
    );
    if (updatedUser == null || !mounted) return;
    setState(() {
      _user = Future<Map<String, dynamic>>.value(updatedUser);
    });
    widget.onProfileUpdated?.call(updatedUser);
    _showSnack('Target tabungan emas berhasil diperbarui.');
  }

  void _openBrankasDokumen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SimpanSertifikatPage(assets: widget.assets),
      ),
    );
  }

  Future<void> _openChangePinSheet() async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _ChangePinSheet(),
    );
    if (message != null && mounted) {
      _showSnack(message);
    }
  }

  Future<void> _togglePriceAlert(bool enabled) async {
    if (_isUpdatingNotification) return;
    setState(() => _isUpdatingNotification = true);
    try {
      final updatedUser = await ApiService.updateNotificationPreference(enabled);
      if (!mounted) return;
      setState(() {
        _user = Future<Map<String, dynamic>>.value(updatedUser);
      });
      widget.onProfileUpdated?.call(updatedUser);
      _showSnack(
        enabled
            ? 'Notifikasi harga emas diaktifkan.'
            : 'Notifikasi harga emas dinonaktifkan.',
      );
    } on ApiException catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Gagal memperbarui preferensi notifikasi.');
    } finally {
      if (mounted) {
        setState(() => _isUpdatingNotification = false);
      }
    }
  }

  void _openPusatBantuan() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _HelpCenterSheet(),
    );
  }

  void _openTentangAplikasi() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CeColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AboutAppSheet(),
    );
  }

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
            style: TextStyle(color: CeColors.text, fontSize: 13),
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
        title: const Text('Keluar dari akun?', style: TextStyle(fontSize: 17, color: CeColors.text)),
        content: const Text('Kamu perlu memasukkan email dan PIN lagi untuk masuk.', style: TextStyle(fontSize: 14, color: CeColors.textMuted)),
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
            style: const TextStyle(color: CeColors.text, fontSize: 13),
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
            FutureBuilder<Map<String, dynamic>>(
              future: _user,
              builder: (context, snap) {
                final loading = snap.connectionState != ConnectionState.done;
                final name = (snap.data?['name'] as String?) ??
                    (loading ? 'Memuat...' : 'Pengguna');
                final email = (snap.data?['email'] as String?) ??
                    (snap.hasError ? '${snap.error}' : '');
                final avatarUrl = snap.data?['avatar_url'] as String?;
                final hasAvatar =
                    avatarUrl != null && avatarUrl.trim().isNotEmpty;
                final initial =
                    name.isNotEmpty && !loading ? name[0].toUpperCase() : '?';
                final targetGrams =
                    (snap.data?['target_grams'] as num?)?.toDouble() ?? 10.0;
                final priceAlertEnabled =
                    snap.data?['price_alert_enabled'] != false;
                final targetPercent = targetGrams > 0
                    ? ((totalWeight / targetGrams) * 100).round().clamp(0, 999)
                    : 0;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CeColors.card,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: CeColors.gold,
                              backgroundImage:
                                  hasAvatar ? NetworkImage(avatarUrl) : null,
                              child: hasAvatar
                                  ? null
                                  : Text(
                                      initial,
                                      style: const TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.bold,
                                        color: CeColors.goldDark,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: CeColors.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    email,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: snap.hasError
                                          ? CeColors.red
                                          : CeColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (snap.hasError)
                              IconButton(
                                onPressed: () =>
                                    setState(() => _user = ApiService.getUser()),
                                icon: const Icon(
                                  Icons.refresh,
                                  color: CeColors.gold,
                                ),
                              )
                            else
                              TextButton(
                                onPressed: snap.data == null
                                    ? null
                                    : () => _openEditProfil(snap.data!),
                                child: const Text(
                                  'Edit',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: CeColors.gold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: _Stat(
                              'Total Aset',
                              '${widget.assets.length}',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _Stat(
                              'Total Berat',
                              '${formatGram(totalWeight)} gr',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _Stat('Target', '$targetPercent%'),
                          ),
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
                            ListTile(
                              leading: const Icon(
                                Icons.flag_outlined,
                                color: CeColors.gold,
                                size: 20,
                              ),
                              title: const Text(
                                'Target Tabungan',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: CeColors.text,
                                ),
                              ),
                              subtitle: Text(
                                '${formatGram(targetGrams)} gr',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: CeColors.textMuted,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: CeColors.textMuted,
                                size: 20,
                              ),
                              onTap: () => _openTargetSheet(targetGrams),
                            ),
                            ListTile(
                              leading: const Icon(
                                Icons.folder_copy_outlined,
                                color: CeColors.gold,
                                size: 20,
                              ),
                              title: const Text(
                                'Brankas Dokumen',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: CeColors.text,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: CeColors.textMuted,
                                size: 20,
                              ),
                              onTap: _openBrankasDokumen,
                            ),
                            ListTile(
                              leading: const Icon(
                                Icons.lock_outline,
                                color: CeColors.gold,
                                size: 20,
                              ),
                              title: const Text(
                                'Ubah PIN Keamanan',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: CeColors.text,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: CeColors.textMuted,
                                size: 20,
                              ),
                              onTap: _openChangePinSheet,
                            ),
                            ListTile(
                              leading: const Icon(
                                Icons.notifications_outlined,
                                color: CeColors.gold,
                                size: 20,
                              ),
                              title: const Text(
                                'Notifikasi Harga Emas',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: CeColors.text,
                                ),
                              ),
                              trailing: Switch(
                                value: priceAlertEnabled,
                                activeThumbColor: CeColors.gold,
                                onChanged: _isUpdatingNotification
                                    ? null
                                    : _togglePriceAlert,
                              ),
                            ),
                            ListTile(
                              leading: const Icon(
                                Icons.help_outline,
                                color: CeColors.gold,
                                size: 20,
                              ),
                              title: const Text(
                                'Pusat Bantuan',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: CeColors.text,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: CeColors.textMuted,
                                size: 20,
                              ),
                              onTap: _openPusatBantuan,
                            ),
                            ListTile(
                              leading: const Icon(
                                Icons.info_outline,
                                color: CeColors.gold,
                                size: 20,
                              ),
                              title: const Text(
                                'Tentang Aplikasi',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: CeColors.text,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: CeColors.textMuted,
                                size: 20,
                              ),
                              onTap: _openTentangAplikasi,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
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
            const Center(child: Text('Celengan Emas v1.0.0', style: TextStyle(fontSize: 11, color: Color(0x99D0C5AF)))),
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
          Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: CeColors.gold)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, color: CeColors.textMuted)),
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
                    fontSize: 17,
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
            style: TextStyle(fontSize: 13, color: CeColors.textMuted, height: 1.45),
          ),
          const SizedBox(height: 16),
          const Text(
            'Masukkan PIN Keamanan (4-Digit)',
            style: TextStyle(
              fontSize: 13,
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
              fontSize: 17,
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
              style: const TextStyle(fontSize: 13, color: CeColors.red),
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
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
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

class _TargetTabunganSheet extends StatefulWidget {
  const _TargetTabunganSheet({required this.initialTarget});

  final double initialTarget;

  @override
  State<_TargetTabunganSheet> createState() => _TargetTabunganSheetState();
}

class _TargetTabunganSheetState extends State<_TargetTabunganSheet> {
  static const List<double> _presets = <double>[5, 10, 25, 50, 100];
  late final TextEditingController _controller;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTarget == widget.initialTarget.roundToDouble()
        ? widget.initialTarget.toInt().toString()
        : widget.initialTarget.toString();
    _controller = TextEditingController(text: initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final val = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (val == null || val < 0.01) {
      setState(() => _errorText = 'Target minimal 0,01 gram.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final updatedUser = await ApiService.updateTargetGrams(val);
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
          _errorText = 'Gagal menyimpan target tabungan.';
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final parsed = double.tryParse(_controller.text.trim().replaceAll(',', '.'));

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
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
          const Text(
            'Target Tabungan Emas',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: CeColors.text,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tentukan target gram emas yang ingin Anda capai.',
            style: TextStyle(fontSize: 12, color: CeColors.textMuted),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in _presets)
                CeChip(
                  label: '${preset.toInt()} gr',
                  selected: parsed == preset,
                  onTap: () => setState(() {
                    _controller.text = preset.toInt().toString();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            enabled: !_isSubmitting,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 15, color: CeColors.text),
            decoration: InputDecoration(
              suffixText: 'gram',
              suffixStyle: const TextStyle(
                color: CeColors.gold,
                fontWeight: FontWeight.bold,
              ),
              filled: true,
              fillColor: CeColors.cardDeep,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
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
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 46,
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
                _isSubmitting ? 'Menyimpan...' : 'Simpan Target',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChangePinSheet extends StatefulWidget {
  const _ChangePinSheet();

  @override
  State<_ChangePinSheet> createState() => _ChangePinSheetState();
}

class _ChangePinSheetState extends State<_ChangePinSheet> {
  final TextEditingController _currentPinController = TextEditingController();
  final TextEditingController _newPinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _currentPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final currentPin = _currentPinController.text.trim();
    final newPin = _newPinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    if (!RegExp(r'^\d{4}$').hasMatch(currentPin) ||
        !RegExp(r'^\d{4}$').hasMatch(newPin) ||
        !RegExp(r'^\d{4}$').hasMatch(confirmPin)) {
      setState(() => _errorText = 'Semua kolom PIN harus 4 digit angka.');
      return;
    }
    if (newPin != confirmPin) {
      setState(() => _errorText = 'Konfirmasi PIN baru tidak cocok.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final msg = await ApiService.changePin(
        currentPin: currentPin,
        newPin: newPin,
        newPinConfirmation: confirmPin,
      );
      if (!mounted) return;
      Navigator.of(context).pop(msg);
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
          _errorText = 'Gagal mengubah PIN keamanan.';
          _isSubmitting = false;
        });
      }
    }
  }

  Widget _pinField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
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
        labelText: label,
        labelStyle: const TextStyle(
          fontSize: 12,
          letterSpacing: 0,
          color: CeColors.textMuted,
        ),
        filled: true,
        fillColor: CeColors.cardDeep,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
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
            const Text(
              'Ubah PIN Keamanan',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: CeColors.text,
              ),
            ),
            const SizedBox(height: 14),
            _pinField(_currentPinController, 'PIN Saat Ini (4-Digit)'),
            const SizedBox(height: 10),
            _pinField(_newPinController, 'PIN Baru (4-Digit)'),
            const SizedBox(height: 10),
            _pinField(_confirmPinController, 'Konfirmasi PIN Baru'),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: const TextStyle(fontSize: 12, color: CeColors.red),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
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
                  _isSubmitting ? 'Menyimpan...' : 'Simpan PIN Baru',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpCenterSheet extends StatelessWidget {
  const _HelpCenterSheet();

  @override
  Widget build(BuildContext context) {
    const faqs = <List<String>>[
      [
        'Bagaimana cara mencatat aset emas?',
        'Tekan tombol "Catat Aset Emas" di halaman Beranda, pilih merek logam mulia (ANTAM, Galeri 24, UBS Gold, King Halim & MiniGold, atau Lotus Archi), isi berat gram, harga beli, dan lampirkan sertifikat jika ada.',
      ],
      [
        'Bagaimana harga pasar dan keuntungan dihitung?',
        'Harga emas 24K diperbarui berkala dari pasar internasional dan dikonversi ke Rupiah per gram. Estimasi keuntungan dihitung dari selisih nilai aset saat ini dengan total harga beli Anda.',
      ],
      [
        'Bagaimana cara menyimpan sertifikat emas?',
        'Buka menu "Simpan Sertifikat" di Beranda atau "Brankas Dokumen" di Profil, lalu unggah file PDF atau foto sertifikat Anda (maksimal 5 MB).',
      ],
      [
        'Bagaimana jika saya lupa PIN keamanan?',
        'Pada halaman Masuk Akun, ketuk tombol "Lupa PIN?", lalu ikuti verifikasi OTP melalui Email atau WhatsApp yang terdaftar untuk membuat PIN baru.',
      ],
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
            const Text(
              'Pusat Bantuan',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: CeColors.text,
              ),
            ),
            const SizedBox(height: 12),
            for (final faq in faqs)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                iconColor: CeColors.gold,
                collapsedIconColor: CeColors.textMuted,
                title: Text(
                  faq[0],
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CeColors.text,
                  ),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      faq[1],
                      style: const TextStyle(
                        fontSize: 12,
                        color: CeColors.textMuted,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CeColors.cardDeep,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.support_agent, color: CeColors.gold, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Butuh bantuan lebih lanjut? Hubungi support@celenganemas.id',
                      style: TextStyle(fontSize: 12, color: CeColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutAppSheet extends StatelessWidget {
  const _AboutAppSheet();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
          const Text(
            'Tentang Aplikasi',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: CeColors.text,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CeColors.cardDeep,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Celengan Emas v1.0.0',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: CeColors.gold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Aplikasi pencatat portofolio logam mulia fisik, pemantau harga emas 24K harian, kalkulator investasi, serta brankas digital sertifikat emas.',
                  style: TextStyle(
                    fontSize: 12,
                    color: CeColors.textMuted,
                    height: 1.45,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Dibangun dengan Flutter & Laravel Sanctum API.',
                  style: TextStyle(fontSize: 11, color: CeColors.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
