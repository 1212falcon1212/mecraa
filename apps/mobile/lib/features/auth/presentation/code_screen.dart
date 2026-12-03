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
import 'session_controller.dart';

/// Second sign-in step: the user types the code from the SMS.
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({super.key, required this.challenge});

  final OtpChallenge challenge;

  static const int codeLength = 6;

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> {
  final _controller = TextEditingController();
  Timer? _ticker;
  late int _resendIn = widget.challenge.resendInSeconds;
  bool _busy = false;
  String? _error;
  String? _notice;

  String get _phone => widget.challenge.phone;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.dispose();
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

    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .verifyOtp(phone: _phone, code: code);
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
          .requestOtp(_phone);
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
      title: l10n.authCodeTitle,
      body: l10n.authCodeBody(TrPhone.display(_phone)),
      children: [
        TextField(
          controller: _controller,
          enabled: !_busy,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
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
            if (value.length == CodeScreen.codeLength) _verify();
          },
          onSubmitted: (_) => _verify(),
        ),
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
          label: l10n.authVerify,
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
