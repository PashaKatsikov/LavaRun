import 'beacon_keys.dart';
import 'gateway_endpoint.dart';
import 'legal_links.dart';

// ------------------------------------------------------------------
// RuntimeConfig — single facade over the app identity + veiled secrets.
// Everything the relay layer needs resolves lazily through here so no
// call site touches raw literals or the scrambler directly.
// ------------------------------------------------------------------

class RuntimeConfig {
  const RuntimeConfig._();

  static const String packageId = 'com.lavarun.lavarun';
  static const String marketId = 'com.lavarun.lavarun';
  static const String title = 'Lava Run';

  // Space-free identity token appended to the User-Agent.
  static const String agentTag = 'LavaRun';

  // iOS numeric store id — unused on this Android title.
  static const String appleStoreId = '';

  /// POST endpoint that decides web-vs-game routing.
  static String get verdictEndpoint => revealVerdictUrl();

  /// AppsFlyer dev key (blank until provisioned).
  static String get beaconKey => revealBeaconKey();

  /// Firebase messaging project number (blank until provisioned).
  static String get messagingProject => revealMessagingProject();

  static String get privacyUrl => privacyPageUrl;
  static String get supportUrl => supportPageUrl;
  static String get homeUrl => siteHome;

  // Push promo re-prompt window: 3 days (seconds).
  static const int promoCooldownSeconds = 3 * 24 * 60 * 60;

  // Delay before re-resolving a first callback flagged as organic.
  static const int organicRecheckSeconds = 5;

  // Config request budget.
  static const Duration verdictTimeout = Duration(seconds: 15);

  // Attribution wait budgets.
  static const Duration firstRunAttributionWait = Duration(seconds: 30);
  static const Duration returningAttributionWait = Duration(seconds: 10);
  static const Duration deepLinkWait = Duration(seconds: 5);
}
