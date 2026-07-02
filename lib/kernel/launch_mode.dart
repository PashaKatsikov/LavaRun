/// Which experience a returning launch should resume into.
///
/// [unset]  — routing has not been decided yet (fresh install).
/// [web]    — this install was routed into the portal (gray) experience.
/// [game]   — this install was routed into the native puzzle (white).
enum LaunchMode {
  web,
  game,
  unset;

  static LaunchMode decode(String? raw) {
    switch (raw) {
      case 'web':
        return LaunchMode.web;
      case 'game':
        return LaunchMode.game;
      default:
        return LaunchMode.unset;
    }
  }

  String encode() => name;
}
