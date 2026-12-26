import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// One unreadable catalog used to take every other flow with it.
///
/// `_assetFlows` decoded every `*.json` under the asset prefixes with no
/// guard, so a stray comma threw out of `FlowCatalogLoader.load()`: the HUD
/// opened on nothing and `ext.fanny.run` answered "No flow" with a folder
/// full of perfectly good catalogs. The host-catalog path three lines below
/// had been careful about this since it was written.
const _good = '''
{"flows":[{"id":"smoke","name":"Smoke","layer":"ui","steps":[
  {"id":"back","name":"Back","action":"ui.back","params":{}}
]}]}
''';

const _alsoGood = '''
{"flows":[{"id":"second","name":"Second","layer":"ui","steps":[
  {"id":"back","name":"Back","action":"ui.back","params":{}}
]}]}
''';

/// A comma that should not be there.
const _brokenJson = '{"flows":[,]}';

/// Parses, but one flow in it has no id.
const _brokenFlow = '''
{"flows":[
  {"name":"No id","layer":"ui","steps":[]},
  {"id":"survivor","name":"Survivor","layer":"ui","steps":[
    {"id":"back","name":"Back","action":"ui.back","params":{}}
  ]}
]}
''';

void main() {
  Future<FlowCatalogLoad> load(Map<String, String> files) {
    return FlowCatalogLoader.readCatalogs(files.keys, (key) async {
      final content = files[key];
      if (content == null) throw StateError('no asset "$key"');
      return content;
    });
  }

  test('a catalog that does not parse is skipped, not fatal', () async {
    final load0 = await load({
      'assets/dev_flows/smoke.json': _good,
      'assets/dev_flows/typo.json': _brokenJson,
      'assets/dev_flows/second.json': _alsoGood,
    });

    expect(load0.flows.map((f) => f.id), ['smoke', 'second']);
    expect(load0.notice, contains('assets/dev_flows/typo.json'));
    expect(
      load0.notice,
      contains('Skipped 1 of 3'),
      reason: 'the count is what tells someone a flow is missing on purpose',
    );
  });

  test('one bad flow does not take its siblings', () async {
    final load0 = await load({'assets/dev_flows/mixed.json': _brokenFlow});

    expect(load0.flows.map((f) => f.id), ['survivor']);
    expect(load0.notice, contains('a flow in assets/dev_flows/mixed.json'));
  });

  test('an asset that cannot be read at all is named', () async {
    final gone = await FlowCatalogLoader.readCatalogs(
      ['assets/dev_flows/smoke.json', 'assets/dev_flows/gone.json'],
      (key) async {
        if (key.endsWith('gone.json')) throw StateError('no asset');
        return _good;
      },
    );

    expect(gone.flows.map((f) => f.id), ['smoke']);
    expect(gone.notice, contains('gone.json could not be read'));
  });

  test('nothing wrong, nothing said', () async {
    final load0 = await load({'assets/dev_flows/smoke.json': _good});

    expect(load0.flows.map((f) => f.id), ['smoke']);
    expect(load0.notice, isNull);
  });

  test('asset catalogs are read concurrently', () async {
    var inFlight = 0;
    var maxInFlight = 0;
    final load0 = await FlowCatalogLoader.readCatalogs(
      [
        'assets/dev_flows/smoke.json',
        'assets/dev_flows/second.json',
        'assets/dev_flows/third.json',
      ],
      (key) async {
        inFlight++;
        if (inFlight > maxInFlight) maxInFlight = inFlight;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        inFlight--;
        return key.contains('second') ? _alsoGood : _good;
      },
    );

    expect(load0.flows.map((f) => f.id), ['smoke', 'second', 'smoke']);
    expect(
      maxInFlight,
      greaterThan(1),
      reason: 'reads should overlap via Future.wait, not await one-by-one',
    );
  });
}
