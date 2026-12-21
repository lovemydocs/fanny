import 'package:fanny/src/models/flow_definition.dart';

/// Original asset positions, attached only to the parsed step objects.
final class FlowSourceLocation {
  const FlowSourceLocation._(
    this.assetPath,
    this.flowId,
    this.flowPointer,
    this.pointer,
    this.params,
  );

  static final _locations = Expando<FlowSourceLocation>();

  static FlowSourceLocation? of(FlowStep step) => _locations[step];

  static void attach(FlowDefinition flow, String assetPath, int flowIndex) {
    final seen = <String>{};
    final duplicates = {
      for (final step in flow.steps)
        if (!seen.add(step.id)) step.id,
    };
    final flowPointer = '/flows/$flowIndex';
    for (final (index, step) in flow.steps.indexed) {
      if (duplicates.contains(step.id)) continue;
      _locations[step] = FlowSourceLocation._(
        assetPath,
        flow.id,
        flowPointer,
        '$flowPointer/steps/$index',
        Map.unmodifiable(step.params),
      );
    }
  }

  final String assetPath;
  final String flowId;
  final String flowPointer;
  final String pointer;
  final Map<String, dynamic> params;
}
