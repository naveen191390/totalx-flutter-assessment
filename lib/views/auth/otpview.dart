import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/validation/indian_mobile_validator.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../widgets/app_error_banner.dart';
import '../home/home_view.dart';

class OtpView extends StatefulWidget {
  final String phoneNumber;
  final String rawPhoneNumber;

  const OtpView({
    super.key,
    required this.phoneNumber,
    required this.rawPhoneNumber,
  });

  @override
  State<OtpView> createState() => _OtpViewState();
}

class _OtpViewState extends State<OtpView> {
  final List<TextEditingController> otpControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );

  final List<FocusNode> focusNodes = List.generate(6, (_) => FocusNode());

  Timer? timer;
  int remainingSeconds = 30;
  bool _isResending = false;
  String? _otpError;

  @override
  void initState() {
    super.initState();
    startTimer();
  }

  void startTimer() {
    timer?.cancel();

    setState(() {
      remainingSeconds = 30;
    });

    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (remainingSeconds > 0) {
        setState(() {
          remainingSeconds--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _applyOtp(String value) {
    final cleaned = value.replaceAll(RegExp(r'\D'), '');
    final digits = cleaned.length > 6 ? cleaned.substring(0, 6) : cleaned;

    for (var index = 0; index < otpControllers.length; index++) {
      otpControllers[index].text = index < digits.length ? digits[index] : '';
    }

    final focusIndex = digits.isEmpty ? 0 : (digits.length > 6 ? 5 : digits.length - 1);
    focusNodes[focusIndex].requestFocus();

    setState(() => _otpError = null);
  }

  Future<void> _pasteOtp() async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clipboard?.text ?? '';
    if (text.trim().isEmpty) {
      setState(() => _otpError = 'No OTP found in the clipboard.');
      return;
    }
    _applyOtp(text);
  }

  Future<void> verifyOtp() async {
    if (!IndianMobileValidator.isValid(widget.rawPhoneNumber)) {
      setState(() => _otpError = IndianMobileValidator.message);
      return;
    }

    final otp = otpControllers.map((controller) => controller.text).join();

    if (!RegExp(r'^[0-9]{4,9}$').hasMatch(otp)) {
      setState(() => _otpError = 'Please enter the complete OTP.');
      return;
    }

    setState(() => _otpError = null);

    final authViewModel = context.read<AuthViewModel>();
    final success = await authViewModel.verifyOtp(widget.rawPhoneNumber, otp);
    if (!mounted) return;

    if (success) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeView()),
        (route) => false,
      );
    }
  }

  Future<void> resendOtp() async {
    if (remainingSeconds > 0 || _isResending) return;
    if (!IndianMobileValidator.isValid(widget.rawPhoneNumber)) {
      setState(() => _otpError = IndianMobileValidator.message);
      return;
    }

    setState(() {
      _isResending = true;
      _otpError = null;
    });

    final authViewModel = context.read<AuthViewModel>();
    final success = await authViewModel.resendOtp(widget.rawPhoneNumber);
    if (!mounted) return;

    setState(() => _isResending = false);

    if (success) {
      startTimer();
    } else {
      setState(() {
        _otpError = authViewModel.errorMessage ?? 'Unable to resend OTP.';
      });
    }
  }

  Widget buildOtpField(int index) {
    return SizedBox(
      width: 48,
      height: 56,
      child: TextFormField(
        controller: otpControllers[index],
        focusNode: focusNodes[index],
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 1,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        autofillHints: index == 0 ? const [AutofillHints.oneTimeCode] : null,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        decoration: const InputDecoration(
          counterText: '',
          contentPadding: EdgeInsets.zero,
        ),
        onChanged: (value) {
          final digits = value.replaceAll(RegExp(r'\D'), '');
          if (digits.length > 1) {
            _applyOtp(digits);
            return;
          }

          otpControllers[index].text = digits;
          setState(() => _otpError = null);

          if (digits.isNotEmpty && index < 5) {
            focusNodes[index + 1].requestFocus();
          } else if (digits.isEmpty && index > 0) {
            focusNodes[index - 1].requestFocus();
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    timer?.cancel();

    for (final controller in otpControllers) {
      controller.dispose();
    }

    for (final node in focusNodes) {
      node.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded),
              ),

              const SizedBox(height: 55),

              Center(
                child: Container(
                  height: 75,
                  width: 75,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(
                    Icons.lock_outline_rounded,
                    size: 38,
                    color: AppColors.primary,
                  ),
                ),
              ),

              const SizedBox(height: 35),

              const Center(
                child: Text(
                  'Verify Your Mobile',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Center(
                child: Text(
                  'Enter the OTP sent to\n${widget.phoneNumber}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: AppColors.muted,
                  ),
                ),
              ),

              const SizedBox(height: 45),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (index) => buildOtpField(index)),
              ),

              const SizedBox(height: 8),

              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _pasteOtp,
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('Paste OTP'),
                ),
              ),

              Consumer<AuthViewModel>(
                builder: (context, viewModel, _) {
                  final errorText = _otpError ?? viewModel.errorMessage;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (errorText != null) ...[
                        AppErrorBanner(message: errorText),
                        const SizedBox(height: 12),
                      ],
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: viewModel.isLoading || _isResending
                              ? null
                              : verifyOtp,
                          child: viewModel.isLoading
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Verify OTP'),
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 12),

              Center(
                child: TextButton(
                  onPressed: remainingSeconds == 0 && !_isResending
                      ? resendOtp
                      : null,
                  child: _isResending
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('Resending...'),
                          ],
                        )
                      : Text(
                          remainingSeconds > 0
                              ? 'Resend OTP in 00:${remainingSeconds.toString().padLeft(2, '0')}'
                              : 'Resend OTP',
                          style: TextStyle(
                            color: remainingSeconds > 0
                                ? AppColors.muted
                                : AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 15),

              const Center(
                child: Text(
                  'Did you enter the wrong number?',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ),

              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Change Mobile Number',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
