/// Asset path prefixes scanned for `*.json` flow catalogs.
///
/// The default is `assets/dev_flows/`. A host app can add more prefixes
/// before the runner page loads.
///
/// [extraCatalog] is an optional catalog the host loads itself (network,
/// file, or memory). Fanny does not fetch URLs, and tags what comes back with
/// [extraCatalogLabel]. Return the same JSON as an
/// asset file (`{"flows":[...]}`); a fenced code block is accepted. Null or
/// empty skips. A throw keeps the asset flows and shows the error. Called
/// once when the runner page opens. On the same `id`, the host catalog
/// replaces the asset copy.
abstract final class FannyAssets {
  static final prefixes = <String>['assets/dev_flows/'];

  /// Host-supplied catalog JSON, merged after assets when the runner opens.
  static Future<String?> Function()? extraCatalog;

  /// The tag the flow list puts on flows that came from [extraCatalog].
  ///
  /// Fanny cannot tell where that JSON came from — it asks for a string and
  /// the host decides whether to read a file, hold it in memory or fetch it —
  /// so the host names it. Set it to `Remote` when the catalog comes down
  /// over HTTP and the list says so on every flow it brought.
  static String extraCatalogLabel = 'Host';
}
