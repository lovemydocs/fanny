import 'package:flutter/widgets.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';

/// Provides [FlowRunnerCubit] to the Fanny flow UI without flutter_bloc.
class FlowRunnerScope extends InheritedNotifier<FlowRunnerCubit> {
  const FlowRunnerScope({
    super.key,
    required FlowRunnerCubit cubit,
    required super.child,
  }) : super(notifier: cubit);

  static FlowRunnerCubit watch(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FlowRunnerScope>();
    assert(scope != null, 'No FlowRunnerScope found in context');
    return scope!.notifier!;
  }

  static FlowRunnerCubit read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<FlowRunnerScope>();
    assert(scope != null, 'No FlowRunnerScope found in context');
    return scope!.notifier!;
  }
}
