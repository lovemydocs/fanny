import 'package:fanny/fanny.dart';
import 'package:fanny/src/engine/flow_source_location.dart';
import 'package:flutter_test/flutter_test.dart';

/// The loader the runner page and `ext.fanny.*` share.
///
/// It used to live in the page's State, so the catalog only existed once
/// somebody had opened Fanny — and a tool driving the app opens nothing, which
/// is why `ext.fanny.run` answered "No flow" against a full asset folder.
///
/// There are no flow assets in this package's own test bundle, so what the
/// asset half contributes here is nothing. That is the point: it lets the host
/// half be checked on its own.
const _hostCatalog = '''
{"flows":[{"id":"host_only","name":"Host only","layer":"ui","steps":[
  {"id":"back","name":"Back","action":"ui.back","params":{}}
]}]}
''';

void main() {
  setUp(() {
    FlowHandlerRegistry.instance.clear();
    registerFannyUiHandlers(FlowHandlerRegistry.instance);
    FlowCatalog.replace(const []);
    FannyAssets.extraCatalog = null;
  });

  tearDown(() {
    FannyAssets.extraCatalog = null;
    FlowCatalog.replace(const []);
  });

  testWidgets('the host catalog lands in FlowCatalog', (tester) async {
    FannyAssets.extraCatalog = () async => _hostCatalog;

    final load = await FlowCatalogLoader.load();

    expect(load.flows.map((f) => f.id), contains('host_only'));
    expect(load.hostFlowIds, contains('host_only'));
    expect(load.notice, isNull);
    expect(
      FlowCatalog.byId('host_only'),
      isNotNull,
      reason: 'publishing it is what the service and the page both rely on',
    );
  });

  testWidgets('every flow says where it came from', (tester) async {
    FannyAssets.extraCatalog = () async => _hostCatalog;
    FannyAssets.extraCatalogLabel = 'Remote';
    addTearDown(() => FannyAssets.extraCatalogLabel = 'Host');

    final load = await FlowCatalogLoader.load();

    // An asset flow would carry its asset key here; this bundle has none, so
    // the host half is all there is to read — which is the half that answers
    // "is this one in the build or not?".
    expect(load.sourceById['host_only'], 'Remote');
  });

  testWidgets('asset locations retain JSON array indexes for guarded patches', (
    tester,
  ) async {
    final load = await FlowCatalogLoader.readCatalogs(
      ['assets/flows.json'],
      (_) async => '''
        {"flows":[
          {"id":"first","name":"First","layer":"ui","steps":[]},
          {"id":"checkout","name":"Checkout","layer":"ui","steps":[
            {"id":"start","name":"Start","action":"ui.back","params":{}},
            {"id":"save","name":"Save","action":"ui.tap","params":{"key":"old"}}
          ]}
        ]}
      ''',
    );

    final location = FlowSourceLocation.of(load.flows.last.steps.last)!;
    expect(location.assetPath, 'assets/flows.json');
    expect(location.pointer, '/flows/1/steps/1');
  });

  testWidgets('a host loader that throws keeps the assets and says why', (
    tester,
  ) async {
    FannyAssets.extraCatalog = () async => throw StateError('no network');

    final load = await FlowCatalogLoader.load();

    expect(load.hostFlowIds, isEmpty);
    expect(load.notice, contains('no network'));
  });

  testWidgets('a host catalog that does not parse is a notice, not a throw', (
    tester,
  ) async {
    FannyAssets.extraCatalog = () async => '{"flows": "not a list"}';

    final load = await FlowCatalogLoader.load();

    expect(load.notice, isNotNull);
    expect(load.hostFlowIds, isEmpty);
  });

  testWidgets('ping loads the catalog nobody has opened Fanny to load', (
    tester,
  ) async {
    FannyAssets.extraCatalog = () async => _hostCatalog;
    FlowCatalog.replace(const []);

    final body = await FannyService.handle('ping', const {});

    expect(body['ok'], isTrue);
    expect(body['flows'], 1);
    expect(FlowCatalog.byId('host_only'), isNotNull);
  });
}
