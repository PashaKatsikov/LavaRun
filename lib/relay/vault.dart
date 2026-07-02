import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../env/runtime_config.dart';
import '../kernel/launch_mode.dart';

// ------------------------------------------------------------------
// Vault — persistence for routing state. Non-sensitive flags live in
// SharedPreferences; resolved URLs live in secure storage.
// ------------------------------------------------------------------

class Vault {
  Vault._();

  static final Vault instance = Vault._();

  static const _kMode = 'lr_launch_mode';
  static const _kTarget = 'lr_target';
  static const _kValidUntil = 'lr_valid_until';
  static const _kPromoResumeAt = 'lr_promo_resume_at';
  static const _kPromoGranted = 'lr_promo_granted';
  static const _kPromoOsBlocked = 'lr_promo_os_blocked';
  static const _kPushTarget = 'lr_push_target';

  late SharedPreferences _prefs;
  final FlutterSecureStorage _sealed = const FlutterSecureStorage();

  Future<void> open() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // -- launch mode --

  LaunchMode get launchMode => LaunchMode.decode(_prefs.getString(_kMode));

  Future<void> setLaunchMode(LaunchMode mode) =>
      _prefs.setString(_kMode, mode.encode());

  // -- resolved portal target (secure) --

  Future<String?> readTarget() => _sealed.read(key: _kTarget);

  Future<void> writeTarget(String url) =>
      _sealed.write(key: _kTarget, value: url);

  // -- target expiry --

  int? get validUntil => _prefs.getInt(_kValidUntil);

  Future<void> setValidUntil(int ts) => _prefs.setInt(_kValidUntil, ts);

  bool get targetExpired {
    final ts = validUntil;
    if (ts == null) return true;
    return _nowSeconds >= ts;
  }

  // -- push promo gating --

  bool get promoGranted => _prefs.getBool(_kPromoGranted) ?? false;

  Future<void> setPromoGranted(bool value) =>
      _prefs.setBool(_kPromoGranted, value);

  bool get promoOsBlocked => _prefs.getBool(_kPromoOsBlocked) ?? false;

  Future<void> setPromoOsBlocked() => _prefs.setBool(_kPromoOsBlocked, true);

  Future<void> deferPromo() => _prefs.setInt(
        _kPromoResumeAt,
        _nowSeconds + RuntimeConfig.promoCooldownSeconds,
      );

  /// Whether the push promo stage should be presented before the portal.
  bool get shouldOfferPromo {
    if (promoGranted) return false;
    if (promoOsBlocked) return false;
    final resumeAt = _prefs.getInt(_kPromoResumeAt);
    if (resumeAt == null) return true;
    return _nowSeconds >= resumeAt;
  }

  // -- one-shot push target (secure) --

  Future<void> stashPushTarget(String? url) async {
    if (url == null || url.isEmpty) {
      await _sealed.delete(key: _kPushTarget);
    } else {
      await _sealed.write(key: _kPushTarget, value: url);
    }
  }

  Future<String?> takePushTarget() async {
    final url = await _sealed.read(key: _kPushTarget);
    if (url != null) await _sealed.delete(key: _kPushTarget);
    return url;
  }

  int get _nowSeconds => DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
