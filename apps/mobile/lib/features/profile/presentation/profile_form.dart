import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_scaffold.dart';
import '../../auth/presentation/session_controller.dart';
import '../data/profile_repository.dart';
import '../domain/profile.dart';
import '../domain/profile_failure.dart';
import 'profile_messages.dart';
import 'widgets/avatar_editor.dart';

/// The three profile fields with validation, a live username check and the
/// save button. Used both when the profile is first set up and when it is
/// edited later.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({
    super.key,
    required this.submitLabel,
    this.initialUsername = '',
    this.initialDisplayName = '',
    this.initialBio = '',
    this.onSaved,
    this.onDirtyChanged,
  });

  final String submitLabel;
  final String initialUsername;
  final String initialDisplayName;
  final String initialBio;

  /// Called after the profile was saved and the session updated.
  final VoidCallback? onSaved;

  /// Reports whether the fields differ from their initial values.
  final ValueChanged<bool>? onDirtyChanged;

  /// How long typing must pause before the username is checked.
  static const Duration checkDelay = Duration(milliseconds: 400);

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  late final _username = TextEditingController(text: widget.initialUsername);
  late final _displayName = TextEditingController(
    text: widget.initialDisplayName,
  );
  late final _bio = TextEditingController(text: widget.initialBio);

  Timer? _debounce;
  int _checkGeneration = 0;
  bool _checking = false;
  UsernameStatus? _usernameStatus;

  bool _busy = false;
  bool _dirty = false;
  String? _usernameError;
  String? _displayNameError;
  String? _formError;

  @override
  void dispose() {
    _debounce?.cancel();
    _username.dispose();
    _displayName.dispose();
    _bio.dispose();
    super.dispose();
  }

  String get _normalizedUsername => UsernameRules.normalize(_username.text);
  String get _trimmedDisplayName =>
      _displayName.text.trim().replaceAll(RegExp(r'\s+'), ' ');
  String get _trimmedBio => _bio.text.trim();

  void _updateDirty() {
    final dirty =
        _normalizedUsername != widget.initialUsername ||
        _trimmedDisplayName != widget.initialDisplayName ||
        _trimmedBio != widget.initialBio;
    if (dirty != _dirty) {
      _dirty = dirty;
      widget.onDirtyChanged?.call(dirty);
    }
  }

  void _onUsernameChanged(String _) {
    _debounce?.cancel();
    _checkGeneration++;
    final username = _normalizedUsername;
    setState(() {
      _usernameError = null;
      _formError = null;
      _usernameStatus = null;
      _checking = false;
    });
    _updateDirty();

    // The user's own current name needs no check.
    if (username.isEmpty || username == widget.initialUsername) return;
    if (!UsernameRules.isValid(username)) {
      // Do not complain while the first characters are still being typed.
      if (username.length >= UsernameRules.minLength) {
        setState(() => _usernameStatus = UsernameStatus.invalid);
      }
      return;
    }

    setState(() => _checking = true);
    final generation = _checkGeneration;
    _debounce = Timer(ProfileForm.checkDelay, () async {
      UsernameStatus? status;
      try {
        status = await ref
            .read(profileRepositoryProvider)
            .checkUsername(username);
      } on ProfileFailure {
        // The check is a convenience; saving reports the real outcome.
        status = null;
      }
      if (!mounted || generation != _checkGeneration) return;
      setState(() {
        _checking = false;
        _usernameStatus = status;
      });
    });
  }

  void _onOtherChanged(String _) {
    if (_displayNameError != null || _formError != null) {
      setState(() {
        _displayNameError = null;
        _formError = null;
      });
    } else {
      // Keeps the character counters current.
      setState(() {});
    }
    _updateDirty();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final username = _normalizedUsername;
    final displayName = _trimmedDisplayName;

    final usernameError = !UsernameRules.isValid(username)
        ? l10n.profileUsernameInvalid
        : usernameStatusMessage(
            l10n,
            _usernameStatus ?? UsernameStatus.available,
          );
    final displayNameError = displayName.isEmpty
        ? l10n.profileDisplayNameRequired
        : null;
    if (usernameError != null || displayNameError != null) {
      setState(() {
        _usernameError = usernameError;
        _displayNameError = displayNameError;
      });
      return;
    }

    _debounce?.cancel();
    _checkGeneration++;
    setState(() {
      _busy = true;
      _checking = false;
      _formError = null;
    });
    try {
      final profile = await ref
          .read(profileRepositoryProvider)
          .update(
            username: username == widget.initialUsername ? null : username,
            displayName: displayName,
            bio: _trimmedBio,
          );
      await ref
          .read(sessionControllerProvider.notifier)
          .setProfile(profile.user);
      if (!mounted) return;
      widget.onSaved?.call();
    } on ProfileFailure catch (failure) {
      if (!mounted) return;
      final message = profileFailureMessage(l10n, failure);
      setState(() {
        switch (failure.code) {
          case ProfileFailureCode.usernameTaken:
            _usernameStatus = UsernameStatus.taken;
            _usernameError = message;
          case ProfileFailureCode.usernameReserved:
            _usernameStatus = UsernameStatus.reserved;
            _usernameError = message;
          case ProfileFailureCode.photoTooLarge:
          case ProfileFailureCode.photoUnsupported:
          case ProfileFailureCode.userNotFound:
          case ProfileFailureCode.invalid:
          case ProfileFailureCode.network:
          case ProfileFailureCode.unknown:
            _formError = message;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    final status = _usernameStatus;
    final statusMessage = status == null
        ? null
        : usernameStatusMessage(l10n, status);
    final usernameError = _usernameError ?? statusMessage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: AvatarEditor(
            name: _trimmedDisplayName.isEmpty
                ? _normalizedUsername
                : _trimmedDisplayName,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _username,
          enabled: !_busy,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          textInputAction: TextInputAction.next,
          maxLength: UsernameRules.maxLength,
          inputFormatters: [
            // Spaces are never valid; everything else is checked and
            // explained instead of being swallowed silently.
            FilteringTextInputFormatter.deny(RegExp(r'\s')),
          ],
          decoration: InputDecoration(
            labelText: l10n.profileUsernameLabel,
            helperText: usernameError == null
                ? (status == UsernameStatus.available
                      ? l10n.profileUsernameAvailable
                      : l10n.profileUsernameHelper)
                : null,
            helperMaxLines: 2,
            errorText: usernameError,
            errorMaxLines: 2,
            prefixText: '@',
            counterText: '',
            suffixIcon: _checking
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: SizedBox.square(
                      dimension: AppSpacing.lg,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : status == UsernameStatus.available
                ? Icon(Icons.check_circle_outline, color: scheme.primary)
                : null,
          ),
          onChanged: _onUsernameChanged,
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _displayName,
          enabled: !_busy,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          maxLength: ProfileLimits.displayNameMaxLength,
          decoration: InputDecoration(
            labelText: l10n.profileDisplayNameLabel,
            errorText: _displayNameError,
            counterText: '',
          ),
          onChanged: _onOtherChanged,
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _bio,
          enabled: !_busy,
          textCapitalization: TextCapitalization.sentences,
          minLines: 3,
          maxLines: 5,
          maxLength: ProfileLimits.bioMaxLength,
          decoration: InputDecoration(
            labelText: l10n.profileBioLabel,
            alignLabelWithHint: true,
          ),
          onChanged: _onOtherChanged,
        ),
        if (_formError case final error?) ...[
          const SizedBox(height: AppSpacing.sm),
          AuthErrorText(error),
        ],
        const SizedBox(height: AppSpacing.xl),
        AuthSubmitButton(
          label: widget.submitLabel,
          busy: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
