import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/count_format.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../data/auth_repository.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_models.dart';
import '../domain/tr_phone.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';
import 'password_field.dart';
import 'session_controller.dart';

/// The user types the code from the SMS: on its own to open an account, or
/// together with a new password to replace a forgotten one.
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({super.key, required this.challenge});

  final OtpChallenge challenge;

  static const int codeLength = 6;

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> {
  final _controller = TextEditingController();
  final _password = TextEditingController();
  Timer? _ticker;
  late int _resendIn = widget.challenge.resendInSeconds;
  bool _busy = false;
  String? _error;
  String? _passwordError;
  String? _notice;

  String get _phone => widget.challenge.phone;
  bool get _resetting => widget.challenge.purpose == OtpPurpose.reset;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.dispose();
    _password.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _ticker?.cancel();
    if (_resendIn <= 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _resendIn--);
      if (_resendIn <= 0) timer.cancel();
    });
  }

  Future<void> _verify() async {
    final l10n = AppLocalizations.of(context);
    final code = _controller.text;
    if (code.length != CodeScreen.codeLength || _busy) return;
    final password = _password.text;
    if (_resetting && password.length < PasswordRules.minLength) {
      setState(() => _passwordError = l10n.authPasswordTooShort);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _passwordError = null;
      _notice = null;
    });
    try {
      final repository = ref.read(authRepositoryProvider);
      final session = _resetting
          ? await repository.resetPassword(
              phone: _phone,
              code: code,
              password: password,
            )
          : await repository.verifyOtp(phone: _phone, code: code);
      // The router leaves the sign-in screens once the session exists.
      await ref.read(sessionControllerProvider.notifier).signIn(session);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      _controller.clear();
      setState(() => _error = authFailureMessage(l10n, failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final challenge = await ref
          .read(authRepositoryProvider)
          .requestOtp(_phone, purpose: widget.challenge.purpose);
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _resendIn = challenge.resendInSeconds;
        _notice = l10n.authCodeSent;
      });
      _startCountdown();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = authFailureMessage(l10n, failure);
        if (failure.code == AuthFailureCode.resendTooSoon) {
          _resendIn = failure.retryAfterSeconds ?? _resendIn;
        }
      });
      _startCountdown();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final canResend = _resendIn <= 0 && !_busy;

    return AuthScaffold(
      showBack: true,
      title: _resetting ? l10n.authResetCodeTitle : l10n.authCodeTitle,
      body: _resetting
          ? l10n.authResetCodeBody(TrPhone.display(_phone))
          : l10n.authCodeBody(TrPhone.display(_phone)),
      children: [
        TextField(
          controller: _controller,
          enabled: !_busy,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: _resetting
              ? TextInputAction.next
              : TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(CodeScreen.codeLength),
          ],
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            letterSpacing: AppSpacing.sm,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(labelText: l10n.authCodeLabel),
          onChanged: (value) {
            if (_error != null) setState(() => _error = null);
            // With a password still to type, the button submits.
            if (!_resetting && value.length == CodeScreen.codeLength) {
              _verify();
            }
          },
          onSubmitted: (_) {
            if (!_resetting) _verify();
          },
        ),
        if (_resetting) ...[
          const SizedBox(height: AppSpacing.lg),
          PasswordField(
            controller: _password,
            label: l10n.authNewPasswordLabel,
            enabled: !_busy,
            isNew: true,
            errorText: _passwordError,
            onChanged: (_) {
              if (_passwordError != null) {
                setState(() => _passwordError = null);
              }
            },
            onSubmitted: (_) => _verify(),
          ),
        ],
        if (_error case final error?) ...[
          const SizedBox(height: AppSpacing.sm),
          AuthErrorText(error),
        ] else if (_notice case final notice?) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              notice,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        AuthSubmitButton(
          label: _resetting ? l10n.authResetSubmit : l10n.authVerify,
          busy: _busy,
          onPressed: _verify,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: canResend ? _resend : null,
          child: Text(
            _resendIn > 0
                ? l10n.authResendIn(
                    formatMediaDuration(Duration(seconds: _resendIn)),
                  )
                : l10n.authResend,
          ),
        ),
        TextButton(
          onPressed: _busy ? null : () => context.pop(),
          child: Text(l10n.authChangeNumber),
        ),
      ],
    );
  }
}
