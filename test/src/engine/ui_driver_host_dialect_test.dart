import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fanny knows the framework's own controls by type. These cover the widgets
/// it cannot know by type: a host design system, and Material or Cupertino
/// from `package:material_ui` / `package:cupertino_ui`, whose classes are
/// distinct from the ones inside the SDK.
void main() {
  tearDown(() {
    UiDriver.controlTest = null;
    UiDriver.dialogRouteTest = null;
  });

  group('controlTest', () {
    testWidgets('a host control is missing from the outline without it', (
      tester,
    ) async {
      await tester.pumpWidget(_hostButtonApp());
      await tester.pump();

      expect(UiDriver.screenOutline(), isNot(contains('text="Save"')));
    });

    testWidgets('controlTest puts that control in the outline', (tester) async {
      UiDriver.controlTest = (widget) => widget is _HostButton;

      await tester.pumpWidget(_hostButtonApp());
      await tester.pump();

      expect(UiDriver.screenOutline(), contains('text="Save"'));
    });
  });

  group('typing notifies the field', () {
    testWidgets('a bare EditableText, with no framework TextField above it', (
      tester,
    ) async {
      final changes = <String>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 40,
              child: EditableText(
                key: const ValueKey('hostField'),
                controller: controller,
                focusNode: focusNode,
                style: const TextStyle(fontSize: 14),
                cursorColor: const Color(0xFF000000),
                backgroundCursorColor: const Color(0xFF888888),
                onChanged: changes.add,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      UiDriver.debugNotifyTextChanged(
        tester.state<EditableTextState>(find.byType(EditableText)),
        'ada@field.test',
      );

      expect(changes, ['ada@field.test']);
    });

    testWidgets('a framework TextField, exactly once', (tester) async {
      final changes = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(
              key: const ValueKey('matField'),
              onChanged: changes.add,
            ),
          ),
        ),
      );
      await tester.pump();

      UiDriver.debugNotifyTextChanged(
        tester.state<EditableTextState>(find.byType(EditableText)),
        'field-note',
      );

      expect(changes, ['field-note']);
    });
  });
}

/// A control with no framework interactive widget, no key and no semantics
/// label: the outline can only reach it through [UiDriver.controlTest].
class _HostButton extends StatelessWidget {
  const _HostButton({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      color: const Color(0xFF2196F3),
      child: Text(label),
    );
  }
}

/// No `Scaffold`: it keys its own body slot, which would put the text in the
/// outline whatever [UiDriver.controlTest] says.
Widget _hostButtonApp() {
  return const MaterialApp(home: Center(child: _HostButton(label: 'Save')));
}
