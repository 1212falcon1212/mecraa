import '../../../l10n/app_localizations.dart';
import '../domain/district.dart';
import '../domain/location_failure.dart';

/// "Kadıköy, İstanbul".
String districtLabel(AppLocalizations l10n, District district) {
  return l10n.locationDistrictLabel(district.name, district.provinceName);
}

/// User-facing explanation of a [LocationFailure].
String locationFailureMessage(AppLocalizations l10n, LocationFailure failure) {
  return switch (failure.code) {
    LocationFailureCode.unsupported => l10n.locationErrorUnsupported,
    LocationFailureCode.network => l10n.locationErrorNetwork,
    LocationFailureCode.unknown => l10n.locationErrorUnknown,
  };
}
