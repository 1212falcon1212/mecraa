import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_scaffold.dart';
import 'profile_form.dart';

/// Shown once after sign-up: the user picks a username and a display name
/// before entering the app. The router leaves this screen as soon as the
/// session has a username.
class ProfileSetupScreen extends StatelessWidget {
  const ProfileSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AuthScaffold(
      title: l10n.profileSetupTitle,
      body: l10n.profileSetupBody,
      children: [ProfileForm(submitLabel: l10n.profileSetupSubmit)],
    );
  }
}
