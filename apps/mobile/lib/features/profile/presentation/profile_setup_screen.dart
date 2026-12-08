import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_scaffold.dart';
import '../../auth/presentation/session_controller.dart';
import 'profile_form.dart';

/// Completes registration: the user picks a username and a display name
/// and gives an e-mail address and a password before entering the app. The
/// router leaves this screen as soon as the session's account is complete.
/// An account from before passwords existed fills in only what it lacks.
class ProfileSetupScreen extends ConsumerWidget {
  const ProfileSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Read once: the form keeps its own state while the user types.
    final user = ref.read(sessionControllerProvider).value;

    return AuthScaffold(
      title: l10n.profileSetupTitle,
      body: l10n.profileSetupBody,
      children: [
        ProfileForm(
          submitLabel: l10n.profileSetupSubmit,
          initialUsername: user?.username ?? '',
          initialDisplayName: user?.displayName ?? '',
          initialBio: user?.bio ?? '',
          initialEmail: user?.email ?? '',
          askPassword: !(user?.hasPassword ?? false),
        ),
      ],
    );
  }
}
