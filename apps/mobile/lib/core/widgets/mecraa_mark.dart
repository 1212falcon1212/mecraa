import 'package:flutter/material.dart';

import '../theme/azurea_tokens.dart';

/// Circular Mecraa brand mark.
///
/// Shows [logo] when provided. Until a real logo asset exists it falls back
/// to a lettermark so layouts can be built and tested.
class MecraaMark extends StatelessWidget {
  const MecraaMark({super.key, required this.size, this.logo});

  final double size;
  final ImageProvider? logo;

  static const String _lettermark = 'M';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          shape: BoxShape.circle,
          border: Border.all(color: theme.azurea.turquoiseAccent, width: 2),
        ),
        child: logo == null
            ? FittedBox(
                child: Padding(
                  padding: EdgeInsets.all(size / 4),
                  child: Text(
                    _lettermark,
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
              )
            : Image(image: logo!, fit: BoxFit.cover),
      ),
    );
  }
}
