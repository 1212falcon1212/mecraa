import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../../location/domain/district.dart';
import '../../location/presentation/location_messages.dart';
import '../domain/post.dart';
import 'post_controllers.dart';

/// Lets the user tag a place of their district, or add one by name.
/// Resolves to null when the sheet is dismissed.
Future<PlaceChoice?> showPlaceSheet(
  BuildContext context, {
  required District district,
}) {
  return showModalBottomSheet<PlaceChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _PlaceSheet(district: district),
  );
}

class _PlaceSheet extends ConsumerStatefulWidget {
  const _PlaceSheet({required this.district});

  final District district;

  @override
  ConsumerState<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends ConsumerState<_PlaceSheet> {
  static const Duration _debounce = Duration(milliseconds: 300);
  static const double _heightFactor = 0.75;

  final _controller = TextEditingController();
  Timer? _timer;

  /// The text the list currently shows results for.
  String _query = '';

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    // Rebuild at once for the "add" row; search once typing pauses.
    setState(() {});
    _timer?.cancel();
    _timer = Timer(_debounce, () {
      if (mounted) setState(() => _query = cleanPlaceName(value));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final provider = placeSearchProvider(_query);
    final results = ref.watch(provider);
    final typed = cleanPlaceName(_controller.text);
    final places = results.value ?? const <Place>[];
    final alreadyListed = places.any(
      (place) => place.name.toLowerCase() == typed.toLowerCase(),
    );
    final canAdd =
        typed.length >= PostLimits.placeNameMinLength && !alreadyListed;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: _heightFactor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Text(l10n.placeSheetTitle, style: theme.textTheme.titleLarge),
                  Text(
                    l10n.placeSheetSubtitle(
                      districtLabel(l10n, widget.district),
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _controller,
                    autofocus: true,
                    maxLength: PostLimits.placeNameMaxLength,
                    textInputAction: TextInputAction.search,
                    textCapitalization: TextCapitalization.words,
                    onChanged: _onChanged,
                    decoration: InputDecoration(
                      labelText: l10n.placeSheetSearchLabel,
                      prefixIcon: const Icon(Icons.search),
                      counterText: '',
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (canAdd)
                    ListTile(
                      leading: Icon(
                        Icons.add_location_alt_outlined,
                        color: scheme.primary,
                      ),
                      title: Text(l10n.placeSheetAddNew(typed)),
                      onTap: () => Navigator.of(context).pop(NewPlace(typed)),
                    ),
                  for (final place in places)
                    ListTile(
                      leading: const Icon(Icons.location_on_outlined),
                      title: Text(place.name),
                      onTap: () =>
                          Navigator.of(context).pop(ExistingPlace(place)),
                    ),
                  if (results.isLoading && places.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (results.hasError && !results.isLoading)
                    _SheetMessage(
                      text: l10n.placeSheetLoadError,
                      action: TextButton(
                        onPressed: () => ref.invalidate(provider),
                        child: Text(l10n.locationRetry),
                      ),
                    )
                  else if (places.isEmpty && !results.isLoading)
                    _SheetMessage(
                      text: _query.isEmpty && typed.isEmpty
                          ? l10n.placeSheetEmpty
                          : canAdd
                          ? l10n.placeSheetNoMatch
                          : l10n.placeSheetTooShort,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetMessage extends StatelessWidget {
  const _SheetMessage({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        spacing: AppSpacing.sm,
        children: [
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          ?action,
        ],
      ),
    );
  }
}
