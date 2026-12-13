/// Asset path prefixes scanned for `*.json` flow catalogs.
///
/// The default is `assets/dev_flows/`. A host app can add more prefixes
/// before the runner page loads.
///
/// [extraCatalog] is an optional catalog the host loads itself (network,
/// file, or memory). Fanny does not fetch URLs. Return the same JSON as an
/// asset file (`{"flows":[...]}`); a fenced code block is accepted. Null or
/// empty skips. A throw keeps the asset flows and shows the error. Called
/// once when the runner page opens. On the same `id`, the host catalog
/// replaces the asset copy.
abstract final class FannyAssets {
  static final prefixes = <String>['assets/dev_flows/'];

  /// Host-supplied catalog JSON, merged after assets when the runner opens.
  static Future<String?> Function()? extraCatalog;
}
