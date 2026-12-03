import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_scaffold.dart';
import '../../auth/presentation/session_controller.dart';
import '../data/district_repository.dart';
import '../data/location_service.dart';
import '../domain/district.dart';
import '../domain/location_failure.dart';

/// What went wrong while finding the district, and so which way out to offer.
enum _Problem {
  denied,
  deniedForever,
  serviceOff,
  unavailable,
  unsupported,
  network,
  unknown,
}

/// Shown after sign-in until the user's district is known: explains why
/// location is needed, finds the district from the device position and
/// offers picking it by hand whenever that is not possible.
class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen>
    with WidgetsBindingObserver {
  bool _busy = false;
  _Problem? _problem;
  District? _found;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the settings app: try again without prompting.
    final cameFromSettings =
        _problem == _Problem.deniedForever || _problem == _Problem.serviceOff;
    if (state == AppLifecycleState.resumed && cameFromSettings && !_busy) {
      _locate(askPermission: false, keepProblemOnDenial: true);
    }
  }

  Future<void> _locate({
    bool askPermission = true,
    bool keepProblemOnDenial = false,
  }) async {
    final previous = _problem;
    setState(() {
      _busy = true;
      _problem = null;
    });

    _Problem? problem;
    District? found;
    try {
      final result = await ref
          .read(locationServiceProvider)
          .currentPosition(askPermission: askPermission);
      switch (result) {
        case LocationFix(:final latitude, :final longitude):
          found = await ref
              .read(districtRepositoryProvider)
              .setFromPosition(latitude: latitude, longitude: longitude);
        case LocationDenied():
          problem = keepProblemOnDenial ? previous : _Problem.denied;
        case LocationDeniedForever():
          problem = _Problem.deniedForever;
        case LocationServiceOff():
          problem = _Problem.serviceOff;
        case LocationUnavailable():
          problem = _Problem.unavailable;
      }
    } on LocationFailure catch (failure) {
      problem = switch (failure.code) {
        LocationFailureCode.unsupported => _Problem.unsupported,
        LocationFailureCode.network => _Problem.network,
        LocationFailureCode.unknown => _Problem.unknown,
      };
    } on Object {
      problem = _Problem.unknown;
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
      _found = found;
    });
  }

  Future<void> _confirm(District district) {
    // The router leaves this screen as soon as the session has a district.
    return ref.read(sessionControllerProvider.notifier).setDistrict(district);
  }

  void _pickManually() => context.push(AppRoutes.locationPick);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final found = _found;

    final pickManually = TextButton(
      onPressed: _busy ? null : _pickManually,
      child: Text(l10n.locationPickManually),
    );

    if (found != null) {
      return AuthScaffold(
        title: l10n.locationFoundTitle(found.name),
        body: l10n.locationFoundBody(found.name, found.provinceName),
        children: [
          FilledButton(
            onPressed: () => _confirm(found),
            child: Text(l10n.locationContinue),
          ),
          const SizedBox(height: AppSpacing.sm),
          pickManually,
        ],
      );
    }

    final problem = _problem;
    final opensSettings =
        problem == _Problem.deniedForever || problem == _Problem.serviceOff;

    return AuthScaffold(
      title: l10n.locationTitle,
      body: l10n.locationBody,
      children: [
        if (problem != null) ...[
          AuthErrorText(_problemMessage(l10n, problem)),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (_busy) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.locationFinding,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (opensSettings)
          FilledButton(
            onPressed: _busy ? null : () => _openSettings(problem!),
            child: Text(l10n.locationOpenSettings),
          )
        else
          AuthSubmitButton(
            label: problem == null ? l10n.locationUse : l10n.locationRetry,
            busy: _busy,
            onPressed: _locate,
          ),
        const SizedBox(height: AppSpacing.sm),
        pickManually,
        const SizedBox(height: AppSpacing.xl),
        Text(
          l10n.locationAttribution,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Future<void> _openSettings(_Problem problem) {
    final service = ref.read(locationServiceProvider);
    return problem == _Problem.serviceOff
        ? service.openLocationSettings()
        : service.openAppSettings();
  }

  String _problemMessage(AppLocalizations l10n, _Problem problem) {
    return switch (problem) {
      _Problem.denied => l10n.locationErrorDenied,
      _Problem.deniedForever => l10n.locationErrorDeniedForever,
      _Problem.serviceOff => l10n.locationErrorServiceOff,
      _Problem.unavailable => l10n.locationErrorUnavailable,
      _Problem.unsupported => l10n.locationErrorUnsupported,
      _Problem.network => l10n.locationErrorNetwork,
      _Problem.unknown => l10n.locationErrorUnknown,
    };
  }
}
