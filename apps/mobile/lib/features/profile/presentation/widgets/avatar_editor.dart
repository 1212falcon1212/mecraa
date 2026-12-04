import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/media/media_image.dart';
import '../../../../core/media/photo_messages.dart';
import '../../../../core/media/photo_picker.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/card_avatar.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/auth_scaffold.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../data/profile_repository.dart';
import '../../domain/profile.dart';
import '../../domain/profile_failure.dart';
import '../my_profile_controller.dart';
import '../profile_messages.dart';

enum _AvatarAction { gallery, camera, remove }

/// The signed-in user's profile photo with the controls to add, change or
/// remove it. A chosen photo is uploaded right away, independently of the
/// profile form around it.
class AvatarEditor extends ConsumerStatefulWidget {
  const AvatarEditor({super.key, required this.name});

  /// Used for the initial shown while there is no photo.
  final String name;

  @override
  ConsumerState<AvatarEditor> createState() => _AvatarEditorState();
}

class _AvatarEditorState extends ConsumerState<AvatarEditor> {
  static const double _busyScrimOpacity = 0.6;

  bool _busy = false;
  String? _error;

  Future<void> _choose({required bool hasPhoto}) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<_AvatarAction>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.createPostFromGallery),
              onTap: () => Navigator.of(context).pop(_AvatarAction.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.createPostFromCamera),
              onTap: () => Navigator.of(context).pop(_AvatarAction.camera),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.profileAvatarRemove),
                onTap: () => Navigator.of(context).pop(_AvatarAction.remove),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    final repository = ref.read(profileRepositoryProvider);
    setState(() => _error = null);
    try {
      if (action == _AvatarAction.remove) {
        await _save(repository.removeAvatar);
        return;
      }
      final photo = await ref
          .read(photoPickerProvider)
          .pick(
            action == _AvatarAction.gallery
                ? PhotoSource.gallery
                : PhotoSource.camera,
          );
      if (photo == null || !mounted) return;
      await _save(() => repository.setAvatar(photo));
    } on PhotoPickFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = photoPickFailureMessage(l10n, failure));
    } on ProfileFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = profileFailureMessage(l10n, failure));
    }
  }

  /// Runs [change] and puts the profile it returns into the session.
  Future<void> _save(Future<MyProfile> Function() change) async {
    setState(() => _busy = true);
    try {
      final profile = await change();
      await ref
          .read(sessionControllerProvider.notifier)
          .setProfile(profile.user);
      ref.invalidate(myProfileProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final avatarUrl = ref.watch(sessionControllerProvider).value?.avatarUrl;
    const size = CardAvatarSize.profile;

    return Column(
      spacing: AppSpacing.xs,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            CardAvatar(
              name: widget.name,
              image: avatarUrl == null
                  ? null
                  : ref.watch(mediaImageResolverProvider)(avatarUrl),
              size: size,
              ring: CardAvatarRing.seen,
              semanticLabel: l10n.avatarOf(widget.name),
            ),
            if (_busy)
              Positioned.fill(
                child: Semantics(
                  label: l10n.profileAvatarSaving,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(
                        alpha: _busyScrimOpacity,
                      ),
                      borderRadius: BorderRadius.circular(size.radius),
                    ),
                    child: const Center(
                      child: SizedBox.square(
                        dimension: AppSpacing.xl,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        TextButton(
          onPressed: _busy ? null : () => _choose(hasPhoto: avatarUrl != null),
          child: Text(
            avatarUrl == null
                ? l10n.profileAvatarAdd
                : l10n.profileAvatarChange,
          ),
        ),
        if (_error case final error?) AuthErrorText(error),
      ],
    );
  }
}
