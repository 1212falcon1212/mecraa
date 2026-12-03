import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/azurea_tokens.dart';
import 'app_icon_button.dart';
import 'mecraa_mark.dart';
import 'pressable_scale.dart';

/// The eleven Mecraa services. Only [food] is part of the first release; the
/// rest are listed as "coming soon" and cannot be opened.
enum MecraaService {
  food(Icons.restaurant_outlined, isAvailable: true),
  shops(Icons.storefront_outlined),
  flowers(Icons.local_florist_outlined),
  realEstate(Icons.home_work_outlined),
  automotive(Icons.directions_car_outlined),
  courier(Icons.local_shipping_outlined),
  appointments(Icons.event_available_outlined),
  lodging(Icons.hotel_outlined),
  taxi(Icons.local_taxi_outlined),
  careers(Icons.work_outline),
  marketplace(Icons.sell_outlined);

  const MecraaService(this.icon, {this.isAvailable = false});

  /// Placeholder glyph used until the service has a logo asset.
  final IconData icon;
  final bool isAvailable;

  String label(AppLocalizations l10n) {
    return switch (this) {
      MecraaService.food => l10n.serviceFood,
      MecraaService.shops => l10n.serviceShops,
      MecraaService.flowers => l10n.serviceFlowers,
      MecraaService.realEstate => l10n.serviceRealEstate,
      MecraaService.automotive => l10n.serviceAutomotive,
      MecraaService.courier => l10n.serviceCourier,
      MecraaService.appointments => l10n.serviceAppointments,
      MecraaService.lodging => l10n.serviceLodging,
      MecraaService.taxi => l10n.serviceTaxi,
      MecraaService.careers => l10n.serviceCareers,
      MecraaService.marketplace => l10n.serviceMarketplace,
    };
  }
}

/// Opens the Mecraa Services sheet. Completes with the chosen service, or
/// null when the sheet is dismissed.
Future<MecraaService?> showMecraaServicesSheet(
  BuildContext context, {
  required String districtLabel,
  ImageProvider? logo,
  Map<MecraaService, ImageProvider> serviceLogos = const {},
}) {
  return showModalBottomSheet<MecraaService>(
    context: context,
    isScrollControlled: true,
    builder: (context) => MecraaServicesSheet(
      districtLabel: districtLabel,
      logo: logo,
      serviceLogos: serviceLogos,
      onSelected: (service) => Navigator.of(context).pop(service),
      onClose: () => Navigator.of(context).pop(),
    ),
  );
}

class MecraaServicesSheet extends StatelessWidget {
  const MecraaServicesSheet({
    super.key,
    required this.districtLabel,
    required this.onSelected,
    required this.onClose,
    this.logo,
    this.serviceLogos = const {},
  });

  /// The viewer's current district, e.g. "Kadıköy, İstanbul".
  final String districtLabel;
  final ValueChanged<MecraaService> onSelected;
  final VoidCallback onClose;
  final ImageProvider? logo;
  final Map<MecraaService, ImageProvider> serviceLogos;

  static const int _columns = 3;
  static const double _markSize = 32;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageMargin,
              vertical: AppSpacing.md,
            ),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                MecraaMark(size: _markSize, logo: logo),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.servicesTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        districtLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                AppIconButton(
                  icon: Icons.close,
                  label: l10n.servicesClose,
                  color: scheme.onSurfaceVariant,
                  onPressed: onClose,
                ),
              ],
            ),
          ),
          const Divider(),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tileWidth =
                      (constraints.maxWidth - AppSpacing.sm * (_columns - 1)) /
                      _columns;
                  return Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final service in MecraaService.values)
                        SizedBox(
                          width: tileWidth,
                          child: _ServiceTile(
                            service: service,
                            logo: serviceLogos[service],
                            onTap: service.isAvailable
                                ? () => onSelected(service)
                                : null,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service, this.logo, this.onTap});

  final MecraaService service;
  final ImageProvider? logo;

  /// Null for services that are not available yet.
  final VoidCallback? onTap;

  static const double _logoHeight = 56;
  static const double _disabledOpacity = 0.55;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.azurea;
    final l10n = AppLocalizations.of(context);
    final enabled = onTap != null;
    final name = service.label(l10n);

    return PressableScale(
      enabled: enabled,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: enabled ? name : '$name, ${l10n.servicesComingSoon}',
        child: ExcludeSemantics(
          child: Material(
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.xlAll,
              side: BorderSide(color: tokens.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  spacing: AppSpacing.xs,
                  children: [
                    Opacity(
                      opacity: enabled ? 1 : _disabledOpacity,
                      child: Container(
                        height: _logoHeight,
                        width: double.infinity,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLowest,
                          borderRadius: AppRadius.lgAll,
                          border: Border.all(color: tokens.hairline),
                        ),
                        child: logo == null
                            ? Icon(
                                service.icon,
                                color: enabled
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              )
                            : Padding(
                                padding: const EdgeInsets.all(AppSpacing.xs),
                                child: Image(image: logo!, fit: BoxFit.contain),
                              ),
                      ),
                    ),
                    Text(
                      name,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: enabled
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      enabled ? '' : l10n.servicesComingSoon,
                      style: tokens.mono,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
