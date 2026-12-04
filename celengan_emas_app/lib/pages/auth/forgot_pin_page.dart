import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_service.dart';
import '../common.dart';

class ForgotPinPage extends StatefulWidget {
  const ForgotPinPage({super.key, this.initialMethod = 'wa'});

  final String initialMethod;

  @override
  State<ForgotPinPage> createState() => _ForgotPinPageState();
}

class _ForgotPinPageState extends State<ForgotPinPage> {
  static const int _otpResendCooldownSeconds = 60;

  late String _currentMethod = widget.initialMethod == 'email' ? 'email' : 'wa';
  int _step = 0; // 0 = Target, 1 = Verifikasi OTP, 2 = PIN Baru

  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());
  final List<TextEditingController> _pinControllers =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _pinFocusNodes = List.generate(4, (_) => FocusNode());
  final List<TextEditingController> _confirmPinControllers =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _confirmPinFocusNodes =
      List.generate(4, (_) => FocusNode());

  bool _isLoading = false;
  String? _otpTarget;
  String? _resetToken;
  Timer? _resendTimer;
  int _resendSeconds = 0;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _emailController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    for (final c in _pinControllers) {
      c.dispose();
    }
    for (final f in _pinFocusNodes) {
      f.dispose();
    }
    for (final c in _confirmPinControllers) {
      c.dispose();
    }
    for (final f in _confirmPinFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _targetValue => _currentMethod == 'wa'
      ? ApiService.normalizePhone(_phoneController.text)
      : _emailController.text.trim().toLowerCase();

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: CeColors.text, fontSize: 12),
        ),
        backgroundColor: CeColors.cardHigh,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _startResendCountdown([int seconds = _otpResendCooldownSeconds]) {
    _resendTimer?.cancel();
    if (!mounted) {
      return;
    }
    setState(() => _resendSeconds = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
        return;
      }
      setState(() => _resendSeconds--);
    });
  }

  void _handleDigitChanged(
    int index,
    String value,
    List<TextEditingController> controllers,
    List<FocusNode> focusNodes,
  ) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.isNotEmpty && index < controllers.length - 1) {
      focusNodes[index + 1].requestFocus();
    }
  }

  String? _validateTarget() {
    if (_currentMethod == 'wa') {
      final phone = ApiService.normalizePhone(_phoneController.text);
      if (phone.length < 10 || phone.length > 15) {
        return 'Nomor WhatsApp tidak valid. Gunakan 10–15 digit angka.';
      }
    } else {
      final email = _emailController.text.trim();
      if (email.isEmpty) {
        return 'Alamat email wajib diisi.';
      }
      if (!_isValidEmail(email)) {
        return 'Format alamat email tidak valid.';
      }
    }
    return null;
  }

  Future<void> _handleSendOtp() async {
    if (_isLoading || (_step == 1 && _resendSeconds > 0)) {
      return;
    }
    final error = _validateTarget();
    if (error != null) {
      _showMessage(error);
      return;
    }

    final target = _targetValue;
    setState(() => _isLoading = true);
    try {
      final result = await ApiService.sendForgotPinOtp(
        target: target,
        type: _currentMethod,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _otpTarget = target;
        _step = 1;
        for (final c in _otpControllers) {
          c.clear();
        }
      });
      _showMessage(result.message);
      _startResendCountdown(result.resendCooldownSeconds);
    } on ApiException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('Terjadi kesalahan. Silakan coba lagi.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleVerifyOtp() async {
    final otp = _otpControllers.map((c) => c.text).join();
    if (otp.length != 6) {
      _showMessage('Kode OTP harus 6 digit lengkap.');
      return;
    }

    final target = _otpTarget ?? _targetValue;
    setState(() => _isLoading = true);
    try {
      final result = await ApiService.verifyForgotPinOtp(
        target: target,
        type: _currentMethod,
        code: otp,
      );
      if (!mounted) {
        return;
      }
      _resendTimer?.cancel();
      setState(() {
        _resetToken = result.resetToken;
        _step = 2;
      });
      _showMessage(result.message);
    } on ApiException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('Terjadi kesalahan. Silakan coba lagi.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleResetPin() async {
    final pin = _pinControllers.map((c) => c.text).join();
    final confirmPin = _confirmPinControllers.map((c) => c.text).join();

    if (pin.length != 4) {
      _showMessage('PIN baru harus 4 digit lengkap.');
      return;
    }
    if (confirmPin.length != 4) {
      _showMessage('Konfirmasi PIN baru harus 4 digit lengkap.');
      return;
    }
    if (pin != confirmPin) {
      _showMessage('Konfirmasi PIN baru tidak cocok.');
      return;
    }
    final resetToken = _resetToken;
    if (resetToken == null || resetToken.isEmpty) {
      _showMessage('Sesi verifikasi tidak ditemukan. Silakan ulangi.');
      setState(() => _step = 0);
      return;
    }

    final target = _otpTarget ?? _targetValue;
    setState(() => _isLoading = true);
    try {
      final message = await ApiService.resetForgotPin(
        target: target,
        type: _currentMethod,
        resetToken: resetToken,
        pin: pin,
        pinConfirmation: confirmPin,
      );
      if (!mounted) {
        return;
      }
      _showMessage(message);
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('Terjadi kesalahan. Silakan coba lagi.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _handleBack() {
    if (_step > 0 && !_isLoading) {
      setState(() => _step--);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CeColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  onPressed: _handleBack,
                  icon: const Icon(Icons.arrow_back, color: CeColors.gold),
                  tooltip: 'Kembali',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                ),
              ),
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: CeColors.gold.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Image.asset(
                    'assets/logo_celengan_emas.png',
                    width: 80,
                    height: 80,
                    fit: BoxFit.contain,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'CELENGAN EMAS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: CeColors.gold,
                  letterSpacing: 2.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Lupa PIN',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: CeColors.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _step == 0
                    ? 'Pulihkan akses akun Anda melalui OTP'
                    : _step == 1
                        ? 'Masukkan 6-digit kode OTP verifikasi'
                        : 'Buat 4-digit PIN keamanan baru Anda',
                style: const TextStyle(fontSize: 12, color: CeColors.textMuted),
              ),
              const SizedBox(height: 20),

              // Step Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildStepDot(0, 'Akun'),
                  _buildStepLine(0),
                  _buildStepDot(1, 'OTP'),
                  _buildStepLine(1),
                  _buildStepDot(2, 'PIN Baru'),
                ],
              ),
              const SizedBox(height: 20),

              // Main Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1C1E),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_step == 0) _buildTargetStep(),
                    if (_step == 1) _buildOtpStep(),
                    if (_step == 2) _buildNewPinStep(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepDot(int index, String label) {
    final isActive = _step >= index;
    return Column(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: isActive ? CeColors.gold : CeColors.cardHigh,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            '${index + 1}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isActive ? CeColors.goldDark : CeColors.textMuted,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: isActive ? CeColors.gold : CeColors.textMuted,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _buildStepLine(int index) {
    final isActive = _step > index;
    return Container(
      width: 36,
      height: 2,
      margin: const EdgeInsets.only(bottom: 16, left: 6, right: 6),
      color: isActive ? CeColors.gold : CeColors.cardHigh,
    );
  }

  Widget _buildTargetStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: CeColors.cardDeep,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              _buildMethodTab('wa', Icons.chat, 'WhatsApp'),
              _buildMethodTab('email', Icons.mail, 'Email'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (_currentMethod == 'wa') ...[
          const Text(
            'Nomor WhatsApp Terdaftar',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: CeColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: CeColors.card,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '+62',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: CeColors.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(fontSize: 14, color: CeColors.text),
                  decoration: InputDecoration(
                    hintText: '812-3456-7890',
                    hintStyle:
                        TextStyle(color: Colors.grey[600], fontSize: 14),
                    filled: true,
                    fillColor: CeColors.cardDeep,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ] else ...[
          const Text(
            'Alamat Email Terdaftar',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: CeColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(fontSize: 14, color: CeColors.text),
            decoration: InputDecoration(
              prefixIcon:
                  const Icon(Icons.email_outlined, color: CeColors.gold, size: 18),
              hintText: 'nama@email.com',
              hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
              filled: true,
              fillColor: CeColors.cardDeep,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        _buildPrimaryButton(
          label: 'Kirim Kode OTP',
          onPressed: _isLoading ? null : _handleSendOtp,
        ),
      ],
    );
  }

  Widget _buildMethodTab(String method, IconData icon, String label) {
    final isSelected = _currentMethod == method;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _currentMethod = method),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? CeColors.cardHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: isSelected ? CeColors.gold : const Color(0xFFC6C6CA),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? CeColors.gold : const Color(0xFFC6C6CA),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOtpStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kode OTP dikirim ke ${_otpTarget ?? _targetValue}',
          style: const TextStyle(fontSize: 12, color: CeColors.textMuted),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            6,
            (index) => _buildDigitBox(
              controller: _otpControllers[index],
              focusNode: _otpFocusNodes[index],
              width: 42,
              obscureText: false,
              onChanged: (value) => _handleDigitChanged(
                index,
                value,
                _otpControllers,
                _otpFocusNodes,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Tidak menerima kode?',
              style: TextStyle(fontSize: 11, color: CeColors.textMuted),
            ),
            TextButton(
              onPressed:
                  (_isLoading || _resendSeconds > 0) ? null : _handleSendOtp,
              child: Text(
                _resendSeconds > 0
                    ? 'Kirim Ulang (${_resendSeconds}s)'
                    : 'Kirim Ulang',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: _resendSeconds > 0 ? CeColors.textMuted : CeColors.gold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildPrimaryButton(
          label: 'Verifikasi OTP',
          onPressed: _isLoading ? null : _handleVerifyOtp,
        ),
      ],
    );
  }

  Widget _buildNewPinStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PIN BARU (4-DIGIT)',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: CeColors.text,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            4,
            (index) => _buildDigitBox(
              controller: _pinControllers[index],
              focusNode: _pinFocusNodes[index],
              width: 54,
              obscureText: true,
              onChanged: (value) => _handleDigitChanged(
                index,
                value,
                _pinControllers,
                _pinFocusNodes,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'KONFIRMASI PIN BARU (4-DIGIT)',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: CeColors.text,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            4,
            (index) => _buildDigitBox(
              controller: _confirmPinControllers[index],
              focusNode: _confirmPinFocusNodes[index],
              width: 54,
              obscureText: true,
              onChanged: (value) => _handleDigitChanged(
                index,
                value,
                _confirmPinControllers,
                _confirmPinFocusNodes,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        _buildPrimaryButton(
          label: 'Simpan PIN Baru',
          onPressed: _isLoading ? null : _handleResetPin,
        ),
      ],
    );
  }

  Widget _buildDigitBox({
    required TextEditingController controller,
    required FocusNode focusNode,
    required double width,
    required bool obscureText,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      width: width,
      height: 50,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textAlign: TextAlign.center,
        obscureText: obscureText,
        keyboardType: TextInputType.number,
        maxLength: 1,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: CeColors.text,
        ),
        onChanged: onChanged,
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: CeColors.cardDeep,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: CeColors.gold, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [CeColors.gold, Color(0xFFFFE088), Color(0xFFD4AF37)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: CeColors.goldDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        child: _isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: CeColors.goldDark,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}
