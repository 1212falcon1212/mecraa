import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../data/district_repository.dart';
import '../domain/district.dart';
import '../domain/location_failure.dart';
import 'location_messages.dart';

/// Picks a district by hand: first the province, then one of its districts.
/// Used when the device location is unavailable or not wanted.
class DistrictPickerScreen extends ConsumerStatefulWidget {
  const DistrictPickerScreen({super.key});

  @override
  ConsumerState<DistrictPickerScreen> createState() =>
      _DistrictPickerScreenState();
}

class _DistrictPickerScreenState extends ConsumerState<DistrictPickerScreen> {
  late Future<List<Province>> _provinces;
  Province? _province;
  Future<List<District>>? _districts;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _provinces = _loadProvinces();
  }

  Future<List<Province>> _loadProvinces() =>
      ref.read(districtRepositoryProvider).provinces();

  Future<List<District>> _loadDistricts(Province province) =>
      ref.read(districtRepositoryProvider).districts(province.code);

  void _openProvince(Province province) {
    setState(() {
      _province = province;
      _districts = _loadDistricts(province);
    });
  }

  void _backToProvinces() {
    setState(() {
      _province = null;
      _districts = null;
    });
  }

  Future<void> _select(District district) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(districtRepositoryProvider)
          .setManually(district.id);
      // The router leaves this screen as soon as the session has a district.
      await ref.read(sessionControllerProvider.notifier).setDistrict(saved);
    } on LocationFailure catch (failure) {
      messenger.showSnackBar(
        SnackBar(content: Text(locationFailureMessage(l10n, failure))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final province = _province;

    return PopScope(
      // Back from the district list returns to the province list.
      canPop: province == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToProvinces();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            province == null
                ? l10n.pickerProvinceTitle
                : l10n.pickerDistrictTitle(province.name),
          ),
          bottom: _saving
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(AppSpacing.xs),
                  child: LinearProgressIndicator(),
                )
              : null,
        ),
        body: SafeArea(
          child: province == null
              ? _PickerList<Province>(
                  key: const ValueKey('provinces'),
                  future: _provinces,
                  label: (item) => item.name,
                  onSelected: _openProvince,
                  onRetry: () => setState(() {
                    _provinces = _loadProvinces();
                  }),
                )
              : _PickerList<District>(
                  key: ValueKey(province.code),
                  future: _districts!,
                  label: (item) => item.name,
                  onSelected: _saving ? null : _select,
                  onRetry: () => _openProvince(province),
                ),
        ),
      ),
    );
  }
}

class _PickerList<T> extends StatelessWidget {
  const _PickerList({
    super.key,
    required this.future,
    required this.label,
    required this.onSelected,
    required this.onRetry,
  });

  final Future<List<T>> future;
  final String Function(T item) label;
  final ValueChanged<T>? onSelected;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return FutureBuilder<List<T>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data;
        if (snapshot.hasError || items == null || items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.lg,
                children: [
                  Text(l10n.pickerLoadError),
                  FilledButton.tonal(
                    onPressed: onRetry,
                    child: Text(l10n.locationRetry),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.separated(
          itemCount: items.length,
          separatorBuilder: (context, index) => const Divider(),
          itemBuilder: (context, index) {
            final item = items[index];
            return ListTile(
              title: Text(label(item)),
              trailing: const Icon(Icons.chevron_right),
              onTap: onSelected == null ? null : () => onSelected!(item),
            );
          },
        );
      },
    );
  }
}
