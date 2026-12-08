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
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../posts/data/post_repository.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';
import '../../posts/presentation/place_sheet.dart';
import '../../posts/presentation/post_messages.dart';
import '../data/story_repository.dart';
import '../domain/story.dart';

/// Composer for a photo or video story. Pops with the shared [Story].
class CreateStoryScreen extends ConsumerStatefulWidget {
  const CreateStoryScreen({super.key});

  @override
  ConsumerState<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends ConsumerState<CreateStoryScreen> {
  final _caption = TextEditingController();

  PickedPhoto? _photo;
  PickedVideo? _video;

  /// Id of the chosen photo or video once uploaded, so a failed share does
  /// not upload again.
  String? _uploadedMediaId;

  /// Uploaded fraction of [_video]; null when no upload is running.
  double? _uploadProgress;
  bool _processingVideo = false;
  PlaceChoice? _place;
  PostVisibility _visibility = PostVisibility.public;
  bool _submitting = false;
  String? _error;

  /// Stories fill a phone screen, so the preview is as tall.
  static const double _previewAspectRatio = 9 / 16;
  static const double _previewWidthFactor = 0.6;

  @override
  void initState() {
    super.initState();
    _caption.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  bool get _hasMedia => _photo != null || _video != null;

  bool get _dirty =>
      _hasMedia || _place != null || _caption.text.trim().isNotEmpty;

  Future<void> _pick({required bool video}) async {
    final l10n = AppLocalizations.of(context);
    final source = await showModalBottomSheet<PhotoSource>(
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
              leading: Icon(
                video ? Icons.videocam_outlined : Icons.photo_camera_outlined,
              ),
              title: Text(
                video ? l10n.createPostRecordVideo : l10n.createPostFromCamera,
              ),
              onTap: () => Navigator.of(context).pop(PhotoSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final photo = video
          ? null
          : await ref.read(photoPickerProvider).pick(source);
      final clip = video
          ? await ref.read(videoPickerProvider).pick(source)
          : null;
      if ((photo == null && clip == null) || !mounted) return;
      setState(() {
        _photo = photo;
        _video = clip;
        _uploadedMediaId = null;
        _error = null;
      });
    } on PhotoPickFailure catch (failure) {
      if (!mounted) return;
      setState(
        () => _error = video && failure.code == PhotoPickFailureCode.tooLarge
            ? l10n.videoPickTooLarge
            : photoPickFailureMessage(l10n, failure),
      );
    }
  }

  void _removeMedia() => setState(() {
    _photo = null;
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
    if (!_hasMedia || _submitting) return;
    final l10n = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final uploads = ref.read(postRepositoryProvider);
    final photo = _photo;
    final video = _video;
    try {
      if (photo != null) {
        _uploadedMediaId ??= await uploads.uploadPhoto(photo);
      }
      if (video != null) {
        if (_uploadedMediaId == null) {
          setState(() => _uploadProgress = 0);
          _uploadedMediaId = await uploads.uploadVideo(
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
        await uploads.waitForVideo(_uploadedMediaId!);
      }
      final story = await ref
          .read(storyRepositoryProvider)
          .create(
            StoryDraft(
              photo: photo,
              video: video,
              caption: _caption.text,
              place: _place,
              visibility: _visibility,
            ),
            mediaId: _uploadedMediaId!,
          );
      if (mounted) context.pop(story);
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
        title: Text(l10n.storyDiscardTitle),
        content: Text(l10n.storyDiscardBody),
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
    final photo = _photo;
    final video = _video;

    return PopScope(
      canPop: !_dirty && !_submitting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: l10n.storyClose,
            onPressed: _close,
          ),
          title: Text(l10n.storyCreateTitle),
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                  children: [
                    if (photo != null)
                      Center(
                        child: FractionallySizedBox(
                          widthFactor: _previewWidthFactor,
                          child: AspectRatio(
                            aspectRatio: _previewAspectRatio,
                            child: ClipRRect(
                              borderRadius: AppRadius.lgAll,
                              child: Image.memory(
                                photo.bytes,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      )
                    else if (video != null)
                      _Panel(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: Icon(
                                Icons.movie_outlined,
                                color: scheme.primary,
                              ),
                              title: Text(l10n.createPostVideoSelected),
                              subtitle: Text(
                                switch (_uploadProgress) {
                                  final fraction? =>
                                    l10n.createPostVideoUploading(
                                      (fraction * 100).round(),
                                    ),
                                  null when _processingVideo =>
                                    l10n.createPostVideoProcessing,
                                  null => video.name,
                                },
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_uploadProgress != null || _processingVideo)
                              LinearProgressIndicator(value: _uploadProgress),
                          ],
                        ),
                      )
                    else
                      _Panel(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.section,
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
                                l10n.storyCreatePickTitle,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                l10n.storyCreatePickHint,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: AppSpacing.md,
                                runSpacing: AppSpacing.sm,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => _pick(video: false),
                                    icon: const Icon(Icons.photo_outlined),
                                    label: Text(l10n.storyCreatePhoto),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _pick(video: true),
                                    icon: const Icon(Icons.videocam_outlined),
                                    label: Text(l10n.storyCreateVideo),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_hasMedia)
                      Center(
                        child: TextButton.icon(
                          onPressed: _submitting ? null : _removeMedia,
                          icon: const Icon(Icons.close),
                          label: Text(l10n.storyCreateRemoveMedia),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      controller: _caption,
                      enabled: !_submitting,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                          StoryLimits.captionMaxLength,
                        ),
                      ],
                      decoration: InputDecoration(
                        labelText: l10n.createPostCaptionLabel,
                        hintText: l10n.createPostCaptionHint,
                        counter: Text(
                          l10n.createPostCounter(
                            _caption.text.length,
                            StoryLimits.captionMaxLength,
                          ),
                          style: theme.azurea.mono,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _Panel(
                      child: ListTile(
                        enabled: !_submitting,
                        leading: Icon(Icons.location_on, color: scheme.primary),
                        title: Text(_place?.name ?? l10n.createPostPlaceAdd),
                        subtitle: _place == null
                            ? Text(l10n.storyCreatePlaceHint)
                            : null,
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
                    Text(
                      l10n.createPostVisibilityTitle,
                      style: theme.textTheme.titleSmall,
                    ),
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
                        PostVisibility.public => l10n.storyVisibilityPublicHint(
                          district?.name ?? '',
                        ),
                        PostVisibility.network =>
                          l10n.storyVisibilityNetworkHint,
                      },
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FilledButton.icon(
                      onPressed: _hasMedia && !_submitting ? _share : null,
                      icon: _submitting
                          ? SizedBox.square(
                              dimension: theme.textTheme.titleMedium?.fontSize,
                              child: const CircularProgressIndicator(),
                            )
                          : const Icon(Icons.publish),
                      label: Text(
                        _submitting
                            ? l10n.createPostSubmitting
                            : l10n.storyCreateSubmit,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
