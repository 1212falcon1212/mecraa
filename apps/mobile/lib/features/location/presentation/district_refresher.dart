import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/session_controller.dart';
import '../data/district_repository.dart';
import '../data/location_service.dart';

/// Keeps the signed-in user's district current: when the app opens or comes
/// back to the foreground, and location permission was already granted, the
/// district is resolved again in the background. It never prompts and never
/// shows an error; on any failure the last known district stays.
class DistrictRefresher extends ConsumerStatefulWidget {
  const DistrictRefresher({super.key, required this.child});

  final Widget child;

  /// A walk across the street does not need a refresh on every resume.
  static const Duration minInterval = Duration(minutes: 10);

  @override
  ConsumerState<DistrictRefresher> createState() => _DistrictRefresherState();
}

class _DistrictRefresherState extends ConsumerState<DistrictRefresher>
    with WidgetsBindingObserver {
  DateTime? _lastRefresh;
  bool _running = false;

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
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final user = ref.read(sessionControllerProvider).value;
    // Until a district exists the location screen is in charge.
    if (user?.district == null || _running) return;
    final last = _lastRefresh;
    if (last != null &&
        DateTime.now().difference(last) < DistrictRefresher.minInterval) {
      return;
    }

    _running = true;
    try {
      final result = await ref
          .read(locationServiceProvider)
          .currentPosition(askPermission: false);
      if (result is! LocationFix) return;
      final district = await ref
          .read(districtRepositoryProvider)
          .setFromPosition(
            latitude: result.latitude,
            longitude: result.longitude,
          );
      _lastRefresh = DateTime.now();
      if (!mounted) return;
      final current = ref.read(sessionControllerProvider).value;
      if (current?.id == user!.id && current?.district?.id != district.id) {
        await ref
            .read(sessionControllerProvider.notifier)
            .setDistrict(district);
      }
    } on Object {
      // Deliberately silent, see the class comment.
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Covers app start (the stored session loads asynchronously) and sign-in.
    ref.listen(sessionControllerProvider, (previous, next) {
      if (previous?.value?.id != next.value?.id) {
        _lastRefresh = null;
        _refresh();
      }
    });
    return widget.child;
  }
}
