import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/engine/ui_text_resolver.dart';

/// Kind of finder a [FinderCandidate] proposes.
enum FinderKind {
  key,
  text,
  label,
  type,
  l10n,
}

/// One ready-to-paste finder for an inspected widget.
@immutable
final class FinderCandidate {
  const FinderCandidate({
    required this.kind,
    required this.params,
    required this.matchCount,
    required this.rank,
  });

  final FinderKind kind;

  /// Finder params for a flow step (`key` / `text` / …, plus `index` when
  /// needed to disambiguate).
  final Map<String, dynamic> params;

  /// Live visible matches for [params] via [UiDriver.countVisibleMatches].
  final int matchCount;

  /// Lower is better. Unique key beats unique text, and so on.
  final int rank;

  bool get isUnique => matchCount == 1;

  /// Short badge for the inspector card.
  String get uniquenessLabel =>
      isUnique ? 'Unique' : '$matchCount matches';

  /// Human label for the kind chip (`key`, `l10n`, …).
  String get kindLabel => kind.name;

  /// Display value shown next to [kindLabel].
  String get valueLabel {
    final value = params[kind.name];
    if (value is String && value.isNotEmpty) return value;
    for (final value in params.values) {
      if (value is String && value.isNotEmpty) return value;
    }
    return '';
  }

  /// Params with `index` when more than one widget matches.
  Map<String, dynamic> get stepParams {
    if (isUnique || params.containsKey('index')) {
      return Map<String, dynamic>.from(params);
    }
    return Map<String, dynamic>.from(params);
  }

  FinderCandidate copyWith({
    Map<String, dynamic>? params,
    int? matchCount,
    int? rank,
  }) {
    return FinderCandidate(
      kind: kind,
      params: params ?? this.params,
      matchCount: matchCount ?? this.matchCount,
      rank: rank ?? this.rank,
    );
  }
}

/// Snapshot of one inspect tap: highlight target + ranked finders.
@immutable
final class FinderInspection {
  const FinderInspection({
    required this.target,
    required this.rect,
    required this.candidates,
    required this.selectedIndex,
  });

  final Element target;
  final Rect rect;
  final List<FinderCandidate> candidates;
  final int selectedIndex;

  FinderCandidate? get selected {
    if (candidates.isEmpty) return null;
    if (selectedIndex < 0 || selectedIndex >= candidates.length) {
      return candidates.first;
    }
    return candidates[selectedIndex];
  }

  FinderInspection select(int index) {
    if (index < 0 || index >= candidates.length) return this;
    return FinderInspection(
      target: target,
      rect: rect,
      candidates: candidates,
      selectedIndex: index,
    );
  }
}

/// Live finder extraction, uniqueness, and JSON step helpers for Inspect mode.
final class FinderInspector {
  FinderInspector._();

  static const _kindRank = <FinderKind, int>{
    FinderKind.key: 0,
    FinderKind.l10n: 1,
    FinderKind.text: 2,
    FinderKind.label: 3,
    FinderKind.type: 4,
  };

  /// Hit-tests [global] and builds a ranked inspection, or null on a miss.
  static FinderInspection? inspectAt(Offset global, {int? viewId}) {
    final hit = hitTest(global, viewId: viewId);
    if (hit == null) return null;
    return inspectElement(hit);
  }

  /// Builds ranked candidates for [element] using the live finder resolver.
  static FinderInspection? inspectElement(Element element) {
    final target = highlightTarget(element);
    final rect = UiDriver.globalRectOf(target);
    if (rect == null || rect.isEmpty) return null;

    final candidates = candidatesFor(target);
    if (candidates.isEmpty) {
      return FinderInspection(
        target: target,
        rect: rect,
        candidates: const [],
        selectedIndex: 0,
      );
    }
    return FinderInspection(
      target: target,
      rect: rect,
      candidates: candidates,
      selectedIndex: 0,
    );
  }

  /// Candidate finders for [element], best unique first.
  static List<FinderCandidate> candidatesFor(Element element) {
    final raw = <({FinderKind kind, Map<String, dynamic> params})>[];

    final key = closestValueKey(element);
    if (key != null) {
      raw.add((kind: FinderKind.key, params: {'key': key}));
    }

    final text = textUnderFinger(element) ?? soleTextInControl(element);
    if (text != null) {
      raw.add((kind: FinderKind.text, params: {'text': text}));
      final l10n = UiTextResolver.reverseLookup(text);
      if (l10n != null && l10n.isNotEmpty) {
        raw.add((kind: FinderKind.l10n, params: {'l10n': l10n}));
      }
    }

    final label = closestSemanticsLabel(element);
    if (label != null) {
      raw.add((kind: FinderKind.label, params: {'label': label}));
      if (text == null) {
        final l10n = UiTextResolver.reverseLookup(label);
        if (l10n != null && l10n.isNotEmpty) {
          raw.add((kind: FinderKind.l10n, params: {'l10n': l10n}));
        }
      }
    }

    final type = closestRegisteredType(element);
    if (type != null) {
      raw.add((kind: FinderKind.type, params: {'type': type}));
    }

    final evaluated = <FinderCandidate>[];
    for (final item in raw) {
      final base = Map<String, dynamic>.from(item.params);
      final count = UiDriver.countVisibleMatches(base);
      var params = base;
      if (count > 1) {
        final index = UiDriver.indexAmongVisibleMatches(base, element);
        if (index != null) {
          params = {...base, 'index': index};
        }
      }
      final kindScore = _kindRank[item.kind] ?? 99;
      final uniqueBoost = count == 1 ? 0 : 100;
      evaluated.add(
        FinderCandidate(
          kind: item.kind,
          params: params,
          matchCount: count <= 0 ? 1 : count,
          rank: uniqueBoost + kindScore,
        ),
      );
    }

    evaluated.sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      if (byRank != 0) return byRank;
      return a.valueLabel.compareTo(b.valueLabel);
    });
    return evaluated;
  }

  /// Pretty JSON for one step (`ui.tap` / `ui.waitFor` / `ui.readText`).
  static String stepJson({
    required String action,
    required Map<String, dynamic> params,
    String? name,
  }) {
    final finderName = name ?? finderNameOf(params);
    final prefix = switch (action) {
      'ui.waitFor' => 'wait',
      'ui.readText' => 'read',
      _ => 'tap',
    };
    final step = <String, dynamic>{
      'id': '${prefix}_inspect',
      'name': finderName,
      'action': action,
      'params': Map<String, dynamic>.from(params),
    };
    return const JsonEncoder.withIndent('  ').convert(step);
  }

  static String finderNameOf(Map<String, dynamic> finder) {
    for (final key in const ['key', 'l10n', 'text', 'label', 'type']) {
      final value = finder[key];
      if (value is String && value.isNotEmpty) return value;
    }
    return 'step';
  }

  /// Element under [global], skipping Fanny HUD / inspect chrome.
  ///
  /// Walks the element tree by painted bounds instead of
  /// [WidgetsBinding.hitTestInView]. Inspect mode absorbs the pointer in an
  /// opaque overlay so the app never receives the tap; the binding hit-test
  /// would stop at that overlay and never see the app underneath. Geometry
  /// also stays valid in Flutter web release builds (no debug-only layers).
  static Element? hitTest(Offset global, {int? viewId}) {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return null;

    Element? best;
    var bestArea = double.infinity;
    void visitor(Element element) {
      if (_isFannyHudMeta(element.widget)) return;
      final box = element.renderObject;
      if (box is RenderBox &&
          box.hasSize &&
          box.attached &&
          !box.size.isEmpty) {
        final topLeft = box.localToGlobal(Offset.zero);
        final rect = topLeft & box.size;
        if (rect.contains(global)) {
          final area = rect.width * rect.height;
          if (area > 0 && area <= bestArea) {
            bestArea = area;
            best = element;
          }
        }
      }
      element.visitChildren(visitor);
    }

    visitor(root);
    return best;
  }

  /// Prefer an interactive shell or keyed ancestor for the highlight rect.
  static Element highlightTarget(Element start) {
    Element? shell;
    Element? keyed;
    if (_isInteractiveShell(start.widget)) shell = start;
    final selfKey = start.widget.key;
    if (selfKey is ValueKey) {
      final value = selfKey.value?.toString();
      if (value != null && value.isNotEmpty) keyed = start;
    }

    start.visitAncestorElements((ancestor) {
      if (_isFannyHudMeta(ancestor.widget)) return false;
      if (_isRouteBoundary(ancestor)) return false;
      if (shell == null && _isInteractiveShell(ancestor.widget)) {
        shell = ancestor;
      }
      if (keyed == null) {
        final key = ancestor.widget.key;
        if (key is ValueKey) {
          final value = key.value?.toString();
          if (value != null && value.isNotEmpty) keyed = ancestor;
        }
      }
      return shell == null || keyed == null;
    });
    return shell ?? keyed ?? start;
  }

  static String? closestValueKey(Element start) {
    final selfKey = start.widget.key;
    if (selfKey is ValueKey) {
      final value = selfKey.value?.toString();
      if (value != null && value.isNotEmpty) return value;
    }
    String? found;
    start.visitAncestorElements((ancestor) {
      if (_isFannyHudMeta(ancestor.widget)) return false;
      if (_isRouteBoundary(ancestor)) return false;
      final key = ancestor.widget.key;
      if (key is ValueKey) {
        final value = key.value?.toString();
        if (value != null && value.isNotEmpty) {
          found = value;
          return false;
        }
      }
      return true;
    });
    return found;
  }

  static String? textUnderFinger(Element start) {
    final self = _widgetText(start.widget);
    if (self != null) return self;
    String? found;
    start.visitAncestorElements((ancestor) {
      if (_isFannyHudMeta(ancestor.widget)) return false;
      if (_isRouteBoundary(ancestor)) return false;
      if (_isInteractiveShell(ancestor.widget)) return false;
      final text = _widgetText(ancestor.widget);
      if (text != null) {
        found = text;
        return false;
      }
      return true;
    });
    return found;
  }

  static String? soleTextInControl(Element start) {
    Element? shell = _isInteractiveShell(start.widget) ? start : null;
    if (shell == null) {
      start.visitAncestorElements((ancestor) {
        if (_isFannyHudMeta(ancestor.widget)) return false;
        if (_isRouteBoundary(ancestor)) return false;
        if (_isInteractiveShell(ancestor.widget)) {
          shell = ancestor;
          return false;
        }
        return true;
      });
    }
    final scope = shell ?? start;
    final texts = <String>{};
    void visitor(Element element) {
      if (_isFannyHudMeta(element.widget)) return;
      final text = _widgetText(element.widget);
      if (text != null) texts.add(text);
      element.visitChildren(visitor);
    }

    visitor(scope);
    if (texts.length == 1) return texts.first;
    return null;
  }

  static String? closestSemanticsLabel(Element start) {
    final self = _semanticsLabelOf(start.widget);
    if (self != null) return self;
    String? found;
    start.visitAncestorElements((ancestor) {
      if (_isFannyHudMeta(ancestor.widget)) return false;
      if (_isRouteBoundary(ancestor)) return false;
      final label = _semanticsLabelOf(ancestor.widget);
      if (label != null) {
        found = label;
        return false;
      }
      return true;
    });
    if (found != null) return found;

    Element? shell;
    start.visitAncestorElements((ancestor) {
      if (_isInteractiveShell(ancestor.widget)) {
        shell = ancestor;
        return false;
      }
      return true;
    });
    final scope = shell ?? start;
    String? childLabel;
    void visitor(Element element) {
      if (childLabel != null) return;
      childLabel = _semanticsLabelOf(element.widget);
      if (childLabel != null) return;
      element.visitChildren(visitor);
    }

    visitor(scope);
    return childLabel;
  }

  static String? closestRegisteredType(Element start) {
    final self = UiDriver.registeredTypeName(start.widget);
    if (self != null) return self;
    String? found;
    start.visitAncestorElements((ancestor) {
      if (_isFannyHudMeta(ancestor.widget)) return false;
      if (_isRouteBoundary(ancestor)) return false;
      final name = UiDriver.registeredTypeName(ancestor.widget);
      if (name != null) {
        found = name;
        return false;
      }
      return true;
    });
    return found;
  }

  static bool _isFannyHudMeta(Widget widget) =>
      widget is MetaData &&
      identical(widget.metaData, UiFlowConfig.hudHitTestToken);

  static bool _isRouteBoundary(Element element) {
    final widget = element.widget;
    final type = widget.runtimeType.toString();
    return widget is Navigator ||
        widget is ModalBarrier ||
        type.contains('ModalBarrier') ||
        type.contains('_ModalScopeStatus');
  }

  static bool _isInteractiveShell(Widget widget) {
    return widget is GestureDetector ||
        widget is InkWell ||
        widget is InkResponse ||
        widget is ButtonStyleButton ||
        widget is IconButton ||
        widget is FloatingActionButton ||
        widget is CupertinoButton ||
        widget is ListTile ||
        (UiDriver.controlTest?.call(widget) ?? false);
  }

  static String? _widgetText(Widget widget) {
    if (widget is Text) {
      final data = widget.data ?? widget.textSpan?.toPlainText();
      final trimmed = data?.trim();
      if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    }
    if (widget is RichText) {
      final trimmed = widget.text.toPlainText().trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }

  static String? _semanticsLabelOf(Widget widget) {
    if (widget is Semantics) {
      final properties = widget.properties;
      final label = properties.label?.trim();
      if (label != null && label.isNotEmpty) return label;
      final tooltip = properties.tooltip?.trim();
      if (tooltip != null && tooltip.isNotEmpty) return tooltip;
    }
    if (widget is Tooltip) {
      final message = widget.message?.trim();
      if (message != null && message.isNotEmpty) return message;
    }
    if (widget is IconButton) {
      final tip = widget.tooltip?.trim();
      if (tip != null && tip.isNotEmpty) return tip;
    }
    return null;
  }
}
