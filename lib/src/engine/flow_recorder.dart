import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// Captures live taps, presses, swipes, and typing into Fanny flow JSON.
final class FlowRecorder {
  FlowRecorder();

  static const maxSteps = 200;
  static const _tapSlop = 20.0;
  static const _longPressMs = 500;
  static const _doubleTapMs = 300;

  static FlowRecorder? _active;

  /// True while a recording session owns the global pointer route.
  static bool get isActive => _active != null;

  /// Steps recorded so far by the active session, or 0 when none is running.
  /// Read-only on purpose: the session itself belongs to the launcher.
  static int get activeStepCount => _active?._steps.length ?? 0;

  final ValueNotifier<int> stepCount = ValueNotifier<int>(0);
  final ValueNotifier<String> chipLabel = ValueNotifier<String>(
    'Recording · 0',
  );

  final List<Map<String, dynamic>> _steps = [];
  var _stepSerial = 0;
  PointerRoute? _route;
  var _started = false;

  int? _pointer;
  Offset? _downPosition;
  DateTime? _downTime;
  double? _scrollPixelsAtDown;
  ScrollPosition? _scrollAtDown;
  _HitSnapshot? _downHit;

  DateTime? _lastTapAt;
  Map<String, dynamic>? _lastTapFinder;
  int? _lastTapStepIndex;

  _TrackedField? _trackedField;

  List<Map<String, dynamic>> get steps => List.unmodifiable(_steps);

  void start() {
    if (_started) return;
    if (_active != null && !identical(_active, this)) {
      throw StateError('A flow recording is already active');
    }
    _started = true;
    _active = this;
    _route = _onPointer;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_route!);
    _refreshLabel();
  }

  /// Flushes pending text and returns pretty catalog JSON.
  ///
  /// Null when the catalog does not parse. The session stays active so the
  /// chip can retry after a failed clipboard write.
  String? encodeCatalog() {
    _flushTrackedField();
    final catalog = <String, dynamic>{
      'flows': [
        {
          'id': 'recorded',
          'name': 'Recorded',
          'layer': FlowLayer.ui,
          'steps': List<Map<String, dynamic>>.from(
            _steps.map((step) => Map<String, dynamic>.from(step)),
          ),
        },
      ],
    };
    try {
      final rawFlows = catalog['flows'] as List<dynamic>;
      for (final raw in rawFlows) {
        final flow = Map<String, dynamic>.from(raw as Map);
        // fromJson mutates nested maps via Map.from of params; use a copy.
        FlowDefinitionJson.fromJson(
          jsonDecode(jsonEncode(flow)) as Map<String, dynamic>,
        );
      }
    } catch (_) {
      _refreshLabel(message: 'Invalid JSON');
      return null;
    }
    return const JsonEncoder.withIndent('  ').convert(catalog);
  }

  /// Removes the pointer route. Call after a successful clipboard copy.
  void end() {
    _flushTrackedField(emit: false);
    _detachRoute();
    if (identical(_active, this)) _active = null;
    _started = false;
  }

  void dispose() {
    end();
    stepCount.dispose();
    chipLabel.dispose();
  }

  void _detachRoute() {
    final route = _route;
    if (route == null) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(route);
    _route = null;
  }

  void _onPointer(PointerEvent event) {
    try {
      _handlePointer(event);
    } catch (_) {
      // Bad hit; keep the session alive.
    }
  }

  void _handlePointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      _onDown(event);
      return;
    }
    if (event is PointerCancelEvent) {
      if (_pointer == event.pointer) {
        _clearGesture();
      }
      return;
    }
    if (event is PointerUpEvent) {
      if (_pointer != event.pointer) return;
      _onUp(event);
    }
  }

  void _onDown(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton && event.buttons != 0) return;
    // Only the primary button / touch. Ignore hover and extra fingers.
    if (event.kind == PointerDeviceKind.trackpad) return;
    if (_pointer != null) return;

    final hit = _hitAt(event.position, event.viewId);
    if (hit == null) return;
    if (hit.isFannyChrome) return;

    _pointer = event.pointer;
    _downPosition = event.position;
    _downTime = DateTime.now();
    _downHit = hit;

    final scroll = _scrollableNear(hit.element);
    _scrollAtDown = scroll?.position;
    _scrollPixelsAtDown = _scrollAtDown?.hasPixels == true
        ? _scrollAtDown!.pixels
        : null;

    if (hit.editable != null) {
      _beginTrackingField(hit);
    }
  }

  void _onUp(PointerUpEvent event) {
    final down = _downPosition;
    final downTime = _downTime;
    final hit = _downHit;
    final scrollPixels = _scrollPixelsAtDown;
    final scroll = _scrollAtDown;
    _clearGesture();
    if (down == null || downTime == null || hit == null) return;

    final delta = event.position - down;
    final distance = delta.distance;
    final heldMs = DateTime.now().difference(downTime).inMilliseconds;
    final scrollMoved =
        scroll != null &&
        scroll.hasPixels &&
        scrollPixels != null &&
        (scroll.pixels - scrollPixels).abs() > 0.5;

    if (hit.editable != null) {
      // Focus / type only — no tap step for the field itself.
      return;
    }

    if (scrollMoved || distance >= _tapSlop) {
      _emitSwipe(delta, hit);
      return;
    }

    if (!_hasActionableHandler(hit.element)) {
      _refreshLabel(message: 'No key, label, or text');
      return;
    }

    final finder = _resolveFinder(hit.element);
    if (finder == null) {
      _refreshLabel(message: 'No key, label, or text');
      return;
    }

    if (heldMs >= _longPressMs) {
      _flushTrackedField();
      _emitStep(
        action: 'ui.longPress',
        name: _finderName(finder),
        params: {...finder, 'holdMs': heldMs},
      );
      _lastTapAt = null;
      _lastTapFinder = null;
      _lastTapStepIndex = null;
      return;
    }

    _flushTrackedField();
    final now = DateTime.now();
    final isDouble =
        _lastTapAt != null &&
        _lastTapFinder != null &&
        _lastTapStepIndex != null &&
        now.difference(_lastTapAt!).inMilliseconds <= _doubleTapMs &&
        _finderEquals(_lastTapFinder!, finder);
    if (isDouble) {
      final index = _lastTapStepIndex!;
      if (index >= 0 && index < _steps.length) {
        final previous = Map<String, dynamic>.from(_steps[index]);
        previous['action'] = 'ui.doubleTap';
        previous['id'] = previous['id'].toString().replaceFirst('tap_', 'dbl_');
        _steps[index] = previous;
        _refreshLabel();
      }
      _lastTapAt = null;
      _lastTapFinder = null;
      _lastTapStepIndex = null;
      return;
    }

    final stepIndex = _emitStep(
      action: 'ui.tap',
      name: _finderName(finder),
      params: finder,
    );
    _lastTapAt = now;
    _lastTapFinder = finder;
    _lastTapStepIndex = stepIndex;
  }

  void _clearGesture() {
    _pointer = null;
    _downPosition = null;
    _downTime = null;
    _downHit = null;
    _scrollAtDown = null;
    _scrollPixelsAtDown = null;
  }

  void _emitSwipe(Offset delta, _HitSnapshot hit) {
    _flushTrackedField();
    final direction = _swipeDirection(delta);
    final finder = _resolveFinder(hit.element);
    final params = <String, dynamic>{
      if (finder != null) ...finder,
      'direction': direction,
    };
    _emitStep(
      action: 'ui.swipe',
      name: finder != null ? _finderName(finder) : direction,
      params: params,
    );
    _lastTapAt = null;
    _lastTapFinder = null;
    _lastTapStepIndex = null;
  }

  int? _emitStep({
    required String action,
    required String name,
    required Map<String, dynamic> params,
  }) {
    if (_steps.length >= maxSteps) {
      _refreshLabel(message: 'Recording full');
      return null;
    }
    _stepSerial += 1;
    final prefix = switch (action) {
      'ui.enterText' => 'text',
      'ui.swipe' => 'swipe',
      'ui.longPress' => 'press',
      'ui.doubleTap' => 'dbl',
      _ => 'tap',
    };
    final step = <String, dynamic>{
      'id': '${prefix}_$_stepSerial',
      'name': name,
      'action': action,
      'params': params,
    };
    _steps.add(step);
    stepCount.value = _steps.length;
    _refreshLabel();
    return _steps.length - 1;
  }

  void _beginTrackingField(_HitSnapshot hit) {
    final editable = hit.editable;
    if (editable == null) return;
    final finder = _resolveFinder(editable) ?? _resolveFinder(hit.element);
    if (finder == null) {
      _refreshLabel(message: 'No key, label, or text');
      return;
    }

    final sameField =
        _trackedField != null && _finderEquals(_trackedField!.finder, finder);
    if (sameField) return;

    _flushTrackedField();

    final widget = editable.widget;
    if (widget is! EditableText) return;
    final controller = widget.controller;
    var latest = controller.text;
    void listener() {
      latest = controller.text;
      final tracked = _trackedField;
      if (tracked == null) return;
      tracked.latestText = latest;
      if (!editable.mounted) {
        _flushTrackedField();
      }
    }

    controller.addListener(listener);
    _trackedField = _TrackedField(
      element: editable,
      controller: controller,
      listener: listener,
      finder: finder,
      textAtAttach: controller.text,
      latestText: latest,
    );
  }

  void _flushTrackedField({bool emit = true}) {
    final tracked = _trackedField;
    if (tracked == null) return;
    tracked.controller.removeListener(tracked.listener);
    _trackedField = null;

    if (!emit) return;
    final text = tracked.latestText;
    if (text.isEmpty) return;
    if (text == tracked.textAtAttach) return;

    final params = <String, dynamic>{...tracked.finder, 'text': text};
    // enterText finder is the field; typed string is params.text.
    final nameParams = Map<String, dynamic>.from(tracked.finder);
    _emitStep(
      action: 'ui.enterText',
      name: _finderName(nameParams),
      params: params,
    );
  }

  void _refreshLabel({String? message}) {
    if (message != null) {
      chipLabel.value = message;
      return;
    }
    if (_steps.length >= maxSteps) {
      chipLabel.value = 'Recording full';
      return;
    }
    chipLabel.value = 'Recording · ${_steps.length}';
  }

  static String _swipeDirection(Offset delta) {
    if (delta.dx.abs() >= delta.dy.abs()) {
      return delta.dx >= 0 ? 'right' : 'left';
    }
    return delta.dy >= 0 ? 'down' : 'up';
  }

  static String _finderName(Map<String, dynamic> finder) {
    final key = finder['key'] as String?;
    if (key != null && key.isNotEmpty) return key;
    final text = finder['text'] as String?;
    if (text != null && text.isNotEmpty) return text;
    final label = finder['label'] as String?;
    if (label != null && label.isNotEmpty) return label;
    return 'step';
  }

  static bool _finderEquals(Map<String, dynamic> a, Map<String, dynamic> b) {
    return a['key'] == b['key'] &&
        a['text'] == b['text'] &&
        a['label'] == b['label'] &&
        a['index'] == b['index'];
  }

  _HitSnapshot? _hitAt(Offset global, int viewId) {
    final hitResult = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hitResult, global, viewId);
    if (_frontMostIsFannyHud(hitResult)) {
      final root = WidgetsBinding.instance.rootElement;
      if (root == null) return null;
      return _HitSnapshot(element: root, isFannyChrome: true);
    }

    Element? leaf;
    for (final entry in hitResult.path) {
      final target = entry.target;
      if (target is! RenderObject) continue;
      if (_renderIsUnderFannyHud(target)) continue;
      final element = _elementForRender(target);
      if (element == null) continue;
      leaf = element;
      break;
    }
    if (leaf == null) return null;

    final editable = _findEditable(leaf);
    return _HitSnapshot(element: leaf, editable: editable);
  }

  static Element? _elementForRender(RenderObject target) {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return null;
    Element? host;
    void visitor(Element element) {
      if (host != null) return;
      if (identical(element.renderObject, target)) {
        host = element;
        return;
      }
      element.visitChildren(visitor);
    }

    visitor(root);
    return host;
  }

  static bool _renderIsUnderFannyHud(RenderObject target) {
    RenderObject? current = target;
    while (current != null) {
      if (current is RenderMetaData &&
          identical(current.metaData, UiFlowConfig.hudHitTestToken)) {
        return true;
      }
      current = current.parent;
    }
    return false;
  }

  static bool _frontMostIsFannyHud(HitTestResult hitResult) {
    for (final entry in hitResult.path) {
      final target = entry.target;
      if (target is! RenderObject) continue;
      return _renderIsUnderFannyHud(target);
    }
    return false;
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

  static Element? _findEditable(Element start) {
    if (start.widget is EditableText) return start;
    Element? found;
    start.visitAncestorElements((ancestor) {
      if (_isFannyHudMeta(ancestor.widget)) return false;
      if (_isRouteBoundary(ancestor)) return false;
      if (ancestor.widget is EditableText) {
        found = ancestor;
        return false;
      }
      return true;
    });
    if (found != null) return found;

    // Hit may land on a descendant decorator of the field.
    Element? child;
    void visitor(Element element) {
      if (child != null) return;
      if (element.widget is EditableText) {
        child = element;
        return;
      }
      element.visitChildren(visitor);
    }

    start.visitChildren(visitor);
    return child;
  }

  static ScrollableState? _scrollableNear(Element start) {
    ScrollableState? state;
    start.visitAncestorElements((ancestor) {
      if (ancestor is StatefulElement && ancestor.state is ScrollableState) {
        state = ancestor.state as ScrollableState;
        return false;
      }
      return true;
    });
    return state;
  }

  static bool _hasActionableHandler(Element start) {
    if (start.widget is EditableText) return true;
    var found = false;
    void consider(Widget widget) {
      if (found) return;
      if (widget is GestureDetector && widget.onTap != null) {
        found = true;
        return;
      }
      if (widget is InkWell || widget is InkResponse) {
        found = true;
        return;
      }
      if (widget is ButtonStyleButton ||
          widget is IconButton ||
          widget is FloatingActionButton ||
          widget is CupertinoButton ||
          widget is Checkbox ||
          widget is Switch ||
          widget is SwitchListTile ||
          widget is CheckboxListTile ||
          widget is RadioListTile) {
        found = true;
        return;
      }
      final typeName = widget.runtimeType.toString();
      if (typeName == 'Radio' || typeName.startsWith('Radio<')) {
        found = true;
        return;
      }
      if (widget is ListTile && widget.onTap != null) {
        found = true;
        return;
      }
      // Host design systems (and Material or Cupertino from their standalone
      // packages) are none of the types above.
      if (UiDriver.controlTest?.call(widget) ?? false) {
        found = true;
      }
    }

    consider(start.widget);
    if (found) return true;
    start.visitAncestorElements((ancestor) {
      if (_isFannyHudMeta(ancestor.widget)) return false;
      if (_isRouteBoundary(ancestor)) return false;
      consider(ancestor.widget);
      return !found;
    });
    return found;
  }

  Map<String, dynamic>? _resolveFinder(Element start) {
    // 1. Closest ValueKey toward the finger.
    final key = _closestValueKey(start);
    if (key != null) {
      return _withIndex({'key': key}, start);
    }

    // 2. Text under the finger, or the sole text inside the control.
    final text = _textUnderFinger(start) ?? _soleTextInControl(start);
    if (text != null) {
      return _withIndex({'text': text}, start);
    }

    // 3. Semantics label / tooltip.
    final label = _closestSemanticsLabel(start);
    if (label != null) {
      return _withIndex({'label': label}, start);
    }

    return null;
  }

  Map<String, dynamic> _withIndex(Map<String, dynamic> finder, Element hint) {
    final index = UiDriver.indexAmongVisibleMatches(finder, hint);
    if (index == null) return finder;
    return {...finder, 'index': index};
  }

  static String? _closestValueKey(Element start) {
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

  static String? _textUnderFinger(Element start) {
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

  static String? _soleTextInControl(Element start) {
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

  static String? _closestSemanticsLabel(Element start) {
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

    // Descendants under the interactive shell (icon button with label).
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
    if (widget is EditableText) {
      // Field identity uses key/label; typed value is recorded separately.
      return null;
    }
    return null;
  }

  static String? _semanticsLabelOf(Widget widget) {
    if (widget is! Semantics) return null;
    final properties = widget.properties;
    final label = properties.label?.trim();
    if (label != null && label.isNotEmpty) return label;
    final tooltip = properties.tooltip?.trim();
    if (tooltip != null && tooltip.isNotEmpty) return tooltip;
    return null;
  }
}

final class _HitSnapshot {
  const _HitSnapshot({
    required this.element,
    this.editable,
    this.isFannyChrome = false,
  });

  final Element element;
  final Element? editable;
  final bool isFannyChrome;
}

final class _TrackedField {
  _TrackedField({
    required this.element,
    required this.controller,
    required this.listener,
    required this.finder,
    required this.textAtAttach,
    required this.latestText,
  });

  final Element element;
  final TextEditingController controller;
  final VoidCallback listener;
  final Map<String, dynamic> finder;
  final String textAtAttach;
  String latestText;
}
