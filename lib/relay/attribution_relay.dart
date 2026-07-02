import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../env/beacon_keys.dart';
import '../env/runtime_config.dart';
import 'agent_client.dart';

// ------------------------------------------------------------------
// AttributionRelay — owns the AppsFlyer SDK, gathers install + deep
// link facts, and assembles the merged payload posted to the verdict
// endpoint.
//
// Organic false-positive guard: a first callback flagged "Organic" is
// re-resolved once through the conversion-data endpoint after a short
// wait, because the SDK occasionally mislabels a paid install on the
// very first callback.
//
// The raw attribution keys are forwarded verbatim — the backend relies
// on the full set. Device-side keys are then layered on top.
// ------------------------------------------------------------------

class AttributionRelay {
  AttributionRelay._();

  static final AttributionRelay instance = AttributionRelay._();

  AppsflyerSdk? _sdk;
  Map<String, dynamic>? _install;
  Map<String, dynamic>? _deepLink;
  Map<String, dynamic>? _appOpen;

  final Completer<Map<String, dynamic>> _installReady = Completer();
  final Completer<void> _deepLinkReady = Completer();

  bool _started = false;

  /// Boot the SDK and wire callbacks. No-ops (and resolves immediately)
  /// when no beacon key has been provisioned yet.
  Future<void> start() async {
    if (_started) return;
    _started = true;

    final key = RuntimeConfig.beaconKey;
    if (key.isEmpty) {
      _completeInstall(const {});
      _completeDeepLink();
      return;
    }

    try {
      final options = AppsFlyerOptions(
        afDevKey: key,
        appId: RuntimeConfig.appleStoreId,
        showDebug: kDebugMode,
        timeToWaitForATTUserAuthorization: 10,
      );
      _sdk = AppsflyerSdk(options);

      _sdk!.onInstallConversionData((data) async {
        final payload = _extract(data);
        if (payload['af_status'] == 'Organic') {
          await Future.delayed(
            const Duration(seconds: RuntimeConfig.organicRecheckSeconds),
          );
          final refreshed = await _reresolve();
          _install = refreshed ?? payload;
        } else {
          _install = payload;
        }
        _completeInstall(_install ?? const {});
      });

      _sdk!.onAppOpenAttribution((data) {
        _appOpen = _extract(data);
      });

      _sdk!.onDeepLinking((DeepLinkResult result) {
        final click = result.deepLink?.clickEvent;
        if (click != null) {
          _deepLink = Map<String, dynamic>.from(click);
        }
        _completeDeepLink();
      });

      await _sdk!.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _completeInstall(const {});
      _completeDeepLink();
    }
  }

  Map<String, dynamic> _extract(dynamic data) {
    if (data is Map) {
      final inner = data['payload'] ?? data['data'] ?? data;
      if (inner is Map) return Map<String, dynamic>.from(inner);
    }
    return <String, dynamic>{};
  }

  void _completeInstall(Map<String, dynamic> value) {
    if (!_installReady.isCompleted) _installReady.complete(value);
  }

  void _completeDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  /// Await the install payload, capped by [budget].
  Future<Map<String, dynamic>> awaitInstall(Duration budget) {
    return _installReady.future
        .timeout(budget, onTimeout: () => <String, dynamic>{});
  }

  /// Await the deep link callback, capped by [budget].
  Future<void> awaitDeepLink(Duration budget) {
    return _deepLinkReady.future.timeout(budget, onTimeout: () {});
  }

  Future<String?> installId() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Re-resolve conversion data via the GCD endpoint (organic guard).
  Future<Map<String, dynamic>?> _reresolve() async {
    try {
      final uid = await installId();
      if (uid == null) return null;
      final appId =
          Platform.isIOS ? RuntimeConfig.appleStoreId : RuntimeConfig.packageId;
      final url = revealGcdUrl(appId, uid);
      if (url.isEmpty) return null;
      final resp = await AgentClient.instance.get(
        Uri.parse(url),
        headers: {'authorization': 'Bearer ${RuntimeConfig.beaconKey}'},
      ).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Merge attribution + deep link + device facts into the POST payload.
  Future<Map<String, dynamic>> assemblePayload({
    required String locale,
    String? pushToken,
  }) async {
    final payload = <String, dynamic>{};

    payload.addAll(_install ?? const {});
    _deepLink?.forEach((k, v) => payload.putIfAbsent(k, () => v));
    _appOpen?.forEach((k, v) => payload.putIfAbsent(k, () => v));

    payload['af_id'] = await installId() ?? '';
    payload['bundle_id'] = RuntimeConfig.packageId;
    payload['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    payload['store_id'] = RuntimeConfig.marketId;
    payload['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      payload['push_token'] = pushToken;
    }
    if (RuntimeConfig.messagingProject.isNotEmpty) {
      payload['firebase_project_id'] = RuntimeConfig.messagingProject;
    }

    if (kDebugMode) {
      debugPrint('[AttributionRelay] payload: ${jsonEncode(payload)}');
    }
    return payload;
  }
}
