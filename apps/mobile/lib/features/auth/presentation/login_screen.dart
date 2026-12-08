import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../data/auth_repository.dart';
import '../domain/auth_failure.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';
import 'password_field.dart';
import 'session_controller.dart';

/// Where a signed-out user lands: sign in with a phone number, username or
/// e-mail address and the password, or go on to open an account or to
/// replace a forgotten password.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _identifierError;
  String? _passwordError;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearErrors(String _) {
    if (_identifierError != null || _passwordError != null || _error != null) {
      setState(() {
        _identifierError = null;
        _passwordError = null;
        _error = null;
      });
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final identifier = _identifier.text.trim();
    final password = _password.text;
    if (identifier.isEmpty || password.isEmpty) {
      setState(() {
        _identifierError = identifier.isEmpty
            ? l10n.authIdentifierRequired
            : null;
        _passwordError = password.isEmpty ? l10n.authPasswordRequired : null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .login(identifier: identifier, password: password);
      // The router leaves the sign-in screens once the session exists.
      await ref.read(sessionControllerProvider.notifier).signIn(session);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      _password.clear();
      setState(() => _error = authFailureMessage(l10n, failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return AuthScaffold(
      title: l10n.authLoginTitle,
      body: l10n.authLoginBody,
      children: [
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _identifier,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: InputDecoration(
                  labelText: l10n.authIdentifierLabel,
                  errorText: _identifierError,
                  errorMaxLines: 2,
                ),
                onChanged: _clearErrors,
              ),
              const SizedBox(height: AppSpacing.lg),
              PasswordField(
                controller: _password,
                label: l10n.authPasswordLabel,
                enabled: !_busy,
                errorText: _passwordError,
                onChanged: _clearErrors,
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: AppSpacing.sm),
          AuthErrorText(error),
        ],
        const SizedBox(height: AppSpacing.xl),
        AuthSubmitButton(
          label: l10n.authLoginSubmit,
          busy: _busy,
          onPressed: _submit,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: _busy ? null : () => context.push(AppRoutes.loginReset),
          child: Text(l10n.authForgotPassword),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Divider(),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.authNoAccount,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => context.push(AppRoutes.loginRegister),
              child: Text(l10n.authSignUp),
            ),
          ],
        ),
      ],
    );
  }
}
