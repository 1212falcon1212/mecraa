import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/media/photo_messages.dart';
import '../../../core/media/photo_picker.dart';
import '../../../core/media/video_picker.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/post_media.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../location/domain/district.dart';
import '../../location/presentation/location_messages.dart';
import '../data/post_repository.dart';
import '../domain/post.dart';
import '../domain/post_failure.dart';
import 'place_sheet.dart';
import 'post_messages.dart';

/// Composer for a photo, video or text post. Pops with the created [Post].
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key});

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final _caption = TextEditingController();
  final _text = TextEditingController();

  PostType _type = PostType.photo;
  PickedPhoto? _photo;
  PickedVideo? _video;

  /// Id of [_photo] or [_video] once uploaded, so a failed share does not
  /// upload again.
  String? _uploadedMediaId;

  /// Uploaded fraction of [_video]; null when no upload is running.
  double? _uploadProgress;

  /// True while the API turns the uploaded video into a playable one.
  bool _processingVideo = false;
  PlaceChoice? _place;
  PostVisibility _visibility = PostVisibility.public;
  bool _commentsEnabled = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _caption.addListener(_onEdited);
    _text.addListener(_onEdited);
  }

  @override
  void dispose() {
    _caption.dispose();
    _text.dispose();
    super.dispose();
  }

  void _onEdited() => setState(() {});

  bool get _dirty =>
      _photo != null ||
      _video != null ||
      _place != null ||
      _caption.text.trim().isNotEmpty ||
      _text.text.trim().isNotEmpty;

  bool get _canShare => switch (_type) {
    PostType.photo => _photo != null,
    PostType.video => _video != null,
    PostType.text => _text.text.trim().isNotEmpty,
  };

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    final source = await _askSource(camera: l10n.createPostFromCamera);
    if (source == null) return;

    try {
      final photo = await ref.read(photoPickerProvider).pick(source);
      if (photo == null || !mounted) return;
      setState(() {
        _photo = photo;
        _uploadedMediaId = null;
        _error = null;
      });
    } on PhotoPickFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = photoPickFailureMessage(l10n, failure));
    }
  }

  Future<void> _pickVideo() async {
    final l10n = AppLocalizations.of(context);
    final source = await _askSource(camera: l10n.createPostRecordVideo);
    if (source == null) return;

    try {
      final video = await ref.read(videoPickerProvider).pick(source);
      if (video == null || !mounted) return;
      setState(() {
        _video = video;
        _uploadedMediaId = null;
        _error = null;
      });
    } on PhotoPickFailure catch (failure) {
      if (!mounted) return;
      setState(
        () => _error = failure.code == PhotoPickFailureCode.tooLarge
            ? l10n.videoPickTooLarge
            : photoPickFailureMessage(l10n, failure),
      );
    }
  }

  /// Asks where the photo or video should come from.
  Future<PhotoSource?> _askSource({required String camera}) {
    final l10n = AppLocalizations.of(context);
    return showModalBottomSheet<PhotoSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.createPostFromGallery),
              onTap: () => Navigator.of(context).pop(PhotoSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(camera),
              onTap: () => Navigator.of(context).pop(PhotoSource.camera),
            ),
          ],
        ),
      ),
    );
  }

  void _removePhoto() => setState(() {
    _photo = null;
    _uploadedMediaId = null;
  });

  void _removeVideo() => setState(() {
    _video = null;
    _uploadedMediaId = null;
  });

  Future<void> _pickPlace() async {
    final district = ref.read(sessionControllerProvider).value?.district;
    if (district == null) return;
    final choice = await showPlaceSheet(context, district: district);
    if (choice != null && mounted) setState(() => _place = choice);
  }

  Future<void> _share() async {
    if (!_canShare || _submitting) return;
    final l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final repository = ref.read(postRepositoryProvider);
    final photo = _type == PostType.photo ? _photo : null;
    final video = _type == PostType.video ? _video : null;
    try {
      if (photo != null) {
        _uploadedMediaId ??= await repository.uploadPhoto(photo);
      }
      if (video != null) {
        if (_uploadedMediaId == null) {
          setState(() => _uploadProgress = 0);
          _uploadedMediaId = await repository.uploadVideo(
            video,
            onProgress: (fraction) {
              if (mounted) setState(() => _uploadProgress = fraction);
            },
          );
        }
        if (!mounted) return;
        setState(() {
          _uploadProgress = null;
          _processingVideo = true;
        });
        await repository.waitForVideo(_uploadedMediaId!);
      }
      final post = await repository.create(
        PostDraft(
          type: _type,
          text: _type == PostType.text ? _text.text : _caption.text,
          photo: photo,
          video: video,
          place: _place,
          visibility: _visibility,
          commentsEnabled: _commentsEnabled,
        ),
        mediaId: photo == null && video == null ? null : _uploadedMediaId,
      );
      if (mounted) context.pop(post);
    } on PostFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _uploadProgress = null;
        _processingVideo = false;
        _error = postFailureMessage(l10n, failure);
        // Start over with whatever the API will not accept again.
        if (failure.code == PostFailureCode.photoRejected ||
            failure.code == PostFailureCode.videoFailed) {
          _uploadedMediaId = null;
        }
        if (failure.code == PostFailureCode.placeUnavailable) _place = null;
      });
    }
  }

  Future<void> _close() async {
    if (_submitting) return;
    if (!_dirty) {
      context.pop();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.createPostDiscardTitle),
        content: Text(l10n.createPostDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.createPostDiscardKeep),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.createPostDiscardConfirm),
          ),
        ],
      ),
    );
    if (discard == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final district = ref.watch(sessionControllerProvider).value?.district;

    return PopScope(
      canPop: !_dirty && !_submitting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: l10n.createPostClose,
            onPressed: _close,
          ),
          title: Text(l10n.createPostTitle),
          actions: [
            TextButton(
              onPressed: _canShare && !_submitting ? _share : null,
              child: Text(l10n.createPostShare),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Above the form, so it is seen wherever the form is scrolled.
              if (_error case final error?)
                Semantics(
                  liveRegion: true,
                  child: ColoredBox(
                    color: scheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.pageMargin,
                        vertical: AppSpacing.md,
                      ),
                      child: Text(
                        error,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  children: _fields(l10n, theme, district),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(
    AppLocalizations l10n,
    ThemeData theme,
    District? district,
  ) {
    final scheme = theme.colorScheme;
    return [
      SegmentedButton<PostType>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: PostType.photo,
            icon: const Icon(Icons.photo_outlined),
            label: Text(l10n.createPostTabPhoto),
          ),
          ButtonSegment(
            value: PostType.video,
            icon: const Icon(Icons.videocam_outlined),
            label: Text(l10n.createPostTabVideo),
          ),
          ButtonSegment(
            value: PostType.text,
            icon: const Icon(Icons.notes),
            label: Text(l10n.createPostTabText),
          ),
        ],
        selected: {_type},
        onSelectionChanged: _submitting
            ? null
            : (selection) => setState(() => _type = selection.first),
      ),
      const SizedBox(height: AppSpacing.lg),
      if (_type == PostType.photo) ...[
        _PhotoField(
          photo: _photo,
          enabled: !_submitting,
          onPick: _pickPhoto,
          onRemove: _removePhoto,
        ),
        const SizedBox(height: AppSpacing.lg),
        _CountedField(
          controller: _caption,
          enabled: !_submitting,
          label: l10n.createPostCaptionLabel,
          hint: l10n.createPostCaptionHint,
          maxLength: PostLimits.captionMaxLength,
          minLines: 2,
        ),
      ] else if (_type == PostType.video) ...[
        _VideoField(
          video: _video,
          enabled: !_submitting,
          status: switch (_uploadProgress) {
            final fraction? => l10n.createPostVideoUploading(
              (fraction * 100).round(),
            ),
            null when _processingVideo => l10n.createPostVideoProcessing,
            null => null,
          },
          progress: _uploadProgress,
          onPick: _pickVideo,
          onRemove: _removeVideo,
        ),
        const SizedBox(height: AppSpacing.lg),
        _CountedField(
          controller: _caption,
          enabled: !_submitting,
          label: l10n.createPostCaptionLabel,
          hint: l10n.createPostCaptionHint,
          maxLength: PostLimits.captionMaxLength,
          minLines: 2,
        ),
      ] else
        _CountedField(
          controller: _text,
          enabled: !_submitting,
          label: l10n.createPostTextLabel,
          hint: l10n.createPostTextHint,
          maxLength: PostLimits.textMaxLength,
          minLines: 5,
        ),
      const SizedBox(height: AppSpacing.lg),
      _Panel(
        child: ListTile(
          enabled: !_submitting,
          leading: Icon(Icons.location_on, color: scheme.primary),
          title: Text(_place?.name ?? l10n.createPostPlaceAdd),
          subtitle: _place == null ? Text(l10n.createPostPlaceAddHint) : null,
          trailing: _place == null
              ? const Icon(Icons.chevron_right)
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: l10n.createPostPlaceRemove,
                  onPressed: _submitting
                      ? null
                      : () => setState(() => _place = null),
                ),
          onTap: _pickPlace,
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text(l10n.createPostVisibilityTitle, style: theme.textTheme.titleSmall),
      const SizedBox(height: AppSpacing.sm),
      _Panel(
        child: RadioGroup<PostVisibility>(
          groupValue: _visibility,
          onChanged: (value) {
            if (value != null && !_submitting) {
              setState(() => _visibility = value);
            }
          },
          child: Column(
            children: [
              RadioListTile<PostVisibility>(
                value: PostVisibility.public,
                secondary: const Icon(Icons.public),
                title: Text(l10n.createPostVisibilityPublic),
              ),
              RadioListTile<PostVisibility>(
                value: PostVisibility.network,
                secondary: const Icon(Icons.group_outlined),
                title: Text(l10n.createPostVisibilityNetwork),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        switch (_visibility) {
          PostVisibility.public => l10n.createPostVisibilityPublicHint(
            district == null ? '' : districtLabel(l10n, district),
          ),
          PostVisibility.network => l10n.createPostVisibilityNetworkHint,
        },
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      _Panel(
        child: SwitchListTile(
          value: _commentsEnabled,
          onChanged: _submitting
              ? null
              : (value) => setState(() => _commentsEnabled = value),
          secondary: const Icon(Icons.chat_bubble_outline),
          title: Text(l10n.createPostAllowComments),
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      FilledButton.icon(
        onPressed: _canShare && !_submitting ? _share : null,
        icon: _submitting
            ? SizedBox.square(
                dimension: theme.textTheme.titleMedium?.fontSize,
                child: const CircularProgressIndicator(),
              )
            : const Icon(Icons.publish),
        label: Text(
          _submitting ? l10n.createPostSubmitting : l10n.createPostSubmit,
        ),
      ),
    ];
  }
}

/// Tonal surface with a hairline border, used to group form rows.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: BorderSide(color: theme.azurea.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// The chosen video: its name and size, and how its upload is going. There
/// is no preview; the first frame is made by the API.
class _VideoField extends StatelessWidget {
  const _VideoField({
    required this.video,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
    this.status,
    this.progress,
  });

  final PickedVideo? video;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  /// What is happening to the video while the post is being shared.
  final String? status;

  /// Uploaded fraction; null shows an indeterminate bar while [status] is set.
  final double? progress;

  static const int _bytesPerMegabyte = 1024 * 1024;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final video = this.video;

    if (video == null) {
      return _Panel(
        child: InkWell(
          onTap: enabled ? onPick : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.section * 2,
            ),
            child: Column(
              spacing: AppSpacing.sm,
              children: [
                Icon(
                  Icons.video_call_outlined,
                  size: AppSpacing.section,
                  color: scheme.primary,
                ),
                Text(
                  l10n.createPostPickVideo,
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  l10n.createPostPickVideoHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final megabytes = (video.sizeBytes / _bytesPerMegabyte).toStringAsFixed(1);
    return _Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.movie_outlined, color: scheme.primary),
            title: Text(l10n.createPostVideoSelected),
            subtitle: Text(
              status ?? '${video.name} • $megabytes MB',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.swap_horiz),
                  tooltip: l10n.createPostChangeVideo,
                  onPressed: enabled ? onPick : null,
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: l10n.createPostRemoveVideo,
                  onPressed: enabled ? onRemove : null,
                ),
              ],
            ),
          ),
          if (status != null) LinearProgressIndicator(value: progress),
        ],
      ),
    );
  }
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({
    required this.photo,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
  });

  final PickedPhoto? photo;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final photo = this.photo;

    if (photo == null) {
      return _Panel(
        child: InkWell(
          onTap: enabled ? onPick : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.section * 2,
            ),
            child: Column(
              spacing: AppSpacing.sm,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: AppSpacing.section,
                  color: scheme.primary,
                ),
                Text(
                  l10n.createPostPickPhoto,
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  l10n.createPostPickPhotoHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        ClipRRect(
          borderRadius: AppRadius.xlAll,
          child: AspectRatio(
            aspectRatio: PostMediaView.photoAspectRatio,
            child: Image.memory(
              photo.bytes,
              fit: BoxFit.cover,
              semanticLabel: l10n.createPostPhotoPreview,
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            TextButton.icon(
              onPressed: enabled ? onPick : null,
              icon: const Icon(Icons.swap_horiz),
              label: Text(l10n.createPostChangePhoto),
            ),
            TextButton.icon(
              onPressed: enabled ? onRemove : null,
              icon: const Icon(Icons.delete_outline),
              label: Text(l10n.createPostRemovePhoto),
            ),
          ],
        ),
      ],
    );
  }
}

/// Multi-line text field with an "n/max" counter in the mono style.
class _CountedField extends StatelessWidget {
  const _CountedField({
    required this.controller,
    required this.enabled,
    required this.label,
    required this.hint,
    required this.maxLength,
    required this.minLines,
  });

  final TextEditingController controller;
  final bool enabled;
  final String label;
  final String hint;
  final int maxLength;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return TextField(
      controller: controller,
      enabled: enabled,
      minLines: minLines,
      maxLines: null,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: [_CodePointLimit(maxLength)],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        counter: Text(
          l10n.createPostCounter(controller.text.runes.length, maxLength),
          style: theme.azurea.mono,
        ),
      ),
    );
  }
}

/// Limits text by Unicode code points, which is how the API counts.
class _CodePointLimit extends TextInputFormatter {
  const _CodePointLimit(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.text.runes.length <= max ? newValue : oldValue;
  }
}
