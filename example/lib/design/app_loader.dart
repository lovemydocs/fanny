import 'package:flutter/material.dart';

/// Busy indicator for the example. Registered as `UiDriver.loaderTest`, so
/// Fanny waits for it to disappear before it calls a step settled.
class AppLoader extends StatelessWidget {
  const AppLoader({super.key, this.size = 18, this.label});

  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final indicator = SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
    final text = label;
    if (text == null) return indicator;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        indicator,
        const SizedBox(width: 10),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
