import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../data/auth_repository.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_models.dart';
import '../domain/tr_phone.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';

/// First sign-in step: the user enters their phone number and asks for a
/// verification code. The same screen serves sign-up and sign-in.
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final phone = TrPhone.toE164(_controller.text);
    if (phone == null) {
      setState(() => _error = l10n.authPhoneInvalid);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final challenge = await ref
          .read(authRepositoryProvider)
          .requestOtp(phone);
      if (!mounted) return;
      _openCodeScreen(challenge);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      final wait = failure.retryAfterSeconds;
      if (failure.code == AuthFailureCode.resendTooSoon && wait != null) {
        // A code for this number is already on its way; let the user enter it.
        _openCodeScreen(OtpChallenge(phone: phone, resendInSeconds: wait));
      } else {
        setState(() => _error = authFailureMessage(l10n, failure));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openCodeScreen(OtpChallenge challenge) {
    context.push(AppRoutes.loginCode, extra: challenge);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AuthScaffold(
      title: l10n.authPhoneTitle,
      body: l10n.authPhoneBody,
      children: [
        TextField(
          controller: _controller,
          enabled: !_busy,
          autofocus: true,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          inputFormatters: const [TrPhoneInputFormatter()],
          decoration: InputDecoration(
            labelText: l10n.authPhoneLabel,
            hintText: l10n.authPhoneHint,
            prefixText: '${TrPhone.countryCode} ',
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _submit(),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: AppSpacing.sm),
          AuthErrorText(error),
        ],
        const SizedBox(height: AppSpacing.xl),
        AuthSubmitButton(
          label: l10n.authSendCode,
          busy: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
