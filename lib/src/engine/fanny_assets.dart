/// Asset path prefixes scanned for `*.json` flow catalogs.
///
/// The default is `assets/dev_flows/`. A host app can add more prefixes
/// before the runner page loads.
abstract final class FannyAssets {
  static final prefixes = <String>['assets/dev_flows/'];
}
