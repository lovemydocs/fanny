import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Compact segmented control. Each segment keeps its own [ValueKey].
class AppSegmented extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.labels,
    required this.keys,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final List<String> keys;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    assert(labels.length == keys.length);
    final scheme = Theme.of(context).colorScheme;
    final elevated = scheme.surfaceContainerHighest;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: elevated,
        borderRadius: AppTokens.borderSmall,
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Material(
                color: selectedIndex == i
                    ? scheme.surface
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
                child: InkWell(
                  key: ValueKey(keys[i]),
                  borderRadius: BorderRadius.circular(4),
                  onTap: () => onChanged(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selectedIndex == i
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selectedIndex == i
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
