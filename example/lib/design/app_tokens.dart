import 'package:flutter/material.dart';

/// Spacing / radius / motion scale shared by every design-system widget.
abstract final class AppTokens {
  static const radius = 8.0;
  static const radiusSmall = 6.0;
  static const gap = 12.0;
  static const gapSmall = 8.0;
  static const pagePadding = EdgeInsets.fromLTRB(16, 12, 16, 16);

  /// Crisp micro-interactions on checklist toggles and board moves.
  static const Duration motion = Duration(milliseconds: 180);

  static const tabular = <FontFeature>[FontFeature.tabularFigures()];

  static BorderRadius get border => BorderRadius.circular(radius);
  static BorderRadius get borderSmall => BorderRadius.circular(radiusSmall);
}

/// Icon names resolved for Fanny's `icon` finder (`UiDriver.iconResolver`).
abstract final class AppIcons {
  static const _byName = <String, IconData>{
    'dashboard': Icons.insights_outlined,
    'board': Icons.view_kanban_outlined,
    'schedule': Icons.event_outlined,
    'inbox': Icons.inbox_outlined,
    'settings': Icons.settings_outlined,
    'flows': Icons.play_circle_outline,
    'star': Icons.star_border,
    'starFilled': Icons.star,
    'refresh': Icons.refresh,
    'search': Icons.search,
    'site': Icons.place_outlined,
    'done': Icons.check_circle_outline,
    'warning': Icons.warning_amber_outlined,
    'archive': Icons.archive_outlined,
    'add': Icons.add,
    'open': Icons.open_in_new,
    'offline': Icons.cloud_off_outlined,
  };

  static IconData? byName(String name) => _byName[name];

  static Iterable<String> get names => _byName.keys;
}
