import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../relay/agent_client.dart';
import '../relay/net_probe.dart';
import '../relay/signal_hub.dart';
import '../relay/vault.dart';
import 'offline_stage.dart';

// ------------------------------------------------------------------
// PortalStage — full-bleed WebView shell (the gray experience).
//
// Bundles the hard-won Android fixes: keyboard-safe scrolling, safe-area
// stripping, notch padding in landscape, redirect-loop recovery, and an
// instant styled offline fallback that never flashes the native error
// page.
// ------------------------------------------------------------------

/// Deferred warm-up hook (kept trivial; the engine primes on first load).
Future<void> warmPortal() async {}

class PortalStage extends StatefulWidget {
  const PortalStage({
    super.key,
    required this.target,
    required this.vault,
    required this.netProbe,
    required this.signalHub,
  });

  final String target;
  final Vault vault;
  final NetProbe netProbe;
  final SignalHub signalHub;

  @override
  State<PortalStage> createState() => _PortalStageState();
}

class _PortalStageState extends State<PortalStage> with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinning = true;
  bool _leftForOffline = false;

  StreamSubscription<List<ConnectivityResult>>? _linkSub;
  Timer? _dropDebounce;

  String? _mainFrameUrl;
  int _redirectRetries = 0;

  void _immersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _immersive();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _immersive();

    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(AgentClient.instance.agent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _spinning = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _spinning = false);
            _redirectRetries = 0;
            _stripSafeArea();
            _armKeyboardScroll();
          },
          onWebResourceError: _onResourceError,
          onNavigationRequest: _onNavigation,
        ),
      );

    _tunePlatform();
    _web.loadRequest(Uri.parse(widget.target));

    widget.signalHub.onLiveTarget = (url) {
      if (mounted) _web.loadRequest(Uri.parse(url));
    };

    _linkSub = widget.netProbe.changes.listen((links) {
      final allDown = links.every((l) => l == ConnectivityResult.none);
      if (!allDown) {
        _dropDebounce?.cancel();
        return;
      }
      _dropDebounce?.cancel();
      _dropDebounce = Timer(const Duration(milliseconds: 700), _leaveOffline);
    });
  }

  void _onResourceError(WebResourceError error) {
    if (error.isForMainFrame != true) return;

    final blurb = error.description.toLowerCase();
    final tooManyRedirects = blurb.contains('too_many_redirects') ||
        blurb.contains('too many redirects') ||
        error.errorCode == -1007 ||
        error.errorCode == -9;

    if (tooManyRedirects && _mainFrameUrl != null && _redirectRetries < 3) {
      _redirectRetries++;
      _web.loadRequest(Uri.parse(_mainFrameUrl!));
      return;
    }

    // Cover the native error page immediately with our spinner.
    if (mounted) setState(() => _spinning = true);

    final dnsOrDrop = blurb.contains('name_not_resolved') ||
        blurb.contains('internet_disconnected') ||
        blurb.contains('network_changed') ||
        error.errorCode == -105 ||
        error.errorCode == -106 ||
        error.errorCode == -21;

    if (dnsOrDrop) {
      _leaveOffline();
    } else {
      _maybeLeaveOffline();
    }
  }

  Future<NavigationDecision> _onNavigation(NavigationRequest request) async {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;

    const inline = {'http', 'https', 'about', 'data', 'blob'};
    if (inline.contains(uri.scheme)) {
      if (request.isMainFrame) _mainFrameUrl = request.url;
      return NavigationDecision.navigate;
    }

    _launchExternal(uri);
    return NavigationDecision.prevent;
  }

  Future<void> _maybeLeaveOffline() async {
    if (_leftForOffline) return;
    final reachable = await widget.netProbe.reachable();
    if (reachable || !mounted) return;
    _leaveOffline();
  }

  void _leaveOffline() async {
    if (_leftForOffline || !mounted) return;
    _leftForOffline = true;
    final current = await _web.currentUrl() ?? widget.target;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineStage(
          onRetry: (_) => PortalStage(
            target: current,
            vault: widget.vault,
            netProbe: widget.netProbe,
            signalHub: widget.signalHub,
          ),
        ),
      ),
    );
  }

  void _tunePlatform() {
    if (Platform.isAndroid && _web.platform is AndroidWebViewController) {
      final android = _web.platform as AndroidWebViewController;
      android.setMediaPlaybackRequiresUserGesture(false);
      android.setOnShowFileSelector(_pickFiles);

      final cookies = AndroidWebViewCookieManager(
        AndroidWebViewCookieManagerCreationParams
            .fromPlatformWebViewCookieManagerCreationParams(
          const PlatformWebViewCookieManagerCreationParams(),
        ),
      );
      cookies.setAcceptThirdPartyCookies(android, true);
    }
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        allowMultiple: params.mode == FileSelectorMode.openMultiple,
        type: FileType.any,
      );
      if (picked != null && picked.files.isNotEmpty) {
        return picked.files
            .where((f) => f.path != null)
            .map((f) => Uri.file(f.path!).toString())
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  void _armKeyboardScroll() {
    _web.runJavaScript(r'''
(function(){
  if (window.__lrKbArmed) return;
  window.__lrKbArmed = true;
  function editable(n){
    return n && (n.tagName === 'INPUT' || n.tagName === 'TEXTAREA' || n.isContentEditable);
  }
  function bring(){
    var n = document.activeElement;
    if (!editable(n)) return;
    var vv = window.visualViewport;
    if (vv){
      var r = n.getBoundingClientRect();
      var edge = vv.offsetTop + vv.height;
      if (r.bottom > edge - 20 || r.top < vv.offsetTop){
        n.scrollIntoView({ behavior:'auto', block:'nearest' });
      }
    } else {
      n.scrollIntoView({ behavior:'auto', block:'nearest' });
    }
  }
  document.addEventListener('focusin', function(e){
    if (editable(e.target)) setTimeout(bring, 350);
  });
  if (window.visualViewport){
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function(){
      var h = window.visualViewport.height;
      if (h < prev) setTimeout(bring, 120);
      prev = h;
    });
  }
})();
''');
  }

  void _stripSafeArea() {
    _web.runJavaScript(r'''
(function(){
  if (window.__lrSaRunning) return;
  window.__lrSaRunning = true;
  var ID = '__lrsa';
  var CSS =
    // Zero out CSS env() safe-area variables so sites using
    // env(safe-area-inset-*) don't leave blank notch gaps.
    ':root{' +
      '--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;' +
      '--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;' +
      '--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;' +
      '--safe-top:0px!important;--safe-right:0px!important;' +
      '--safe-bottom:0px!important;--safe-left:0px!important;' +
    '}' +
    // Only remove top-padding/margin from known shell wrappers that
    // mirror the notch inset. Do NOT touch padding-left/right or
    // horizontal margins — the site relies on those for its own layout.
    '.gameview-mobile-header,.app-header,.app-wrapper-header{' +
      'padding-top:0!important;margin-top:0!important;' +
    '}';
  function kbOpen(){
    if (!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }
  function apply(){
    if (kbOpen()) return;
    var head = document.head || document.documentElement;
    if (!head) return;
    var m = document.querySelector('meta[name="viewport"]');
    if (m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content') || '')){
      var c = (m.getAttribute('content') || '').replace(/,?\s*viewport-fit\s*=\s*\w+/ig, '').trim();
      m.setAttribute('content', c + (c ? ', ' : '') + 'viewport-fit=contain');
    }
    var s = document.getElementById(ID);
    if (!s){ s = document.createElement('style'); s.id = ID; head.appendChild(s); }
    if (s.textContent !== CSS) s.textContent = CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var orig = history[fn];
    history[fn] = function(){
      var r = orig.apply(this, arguments);
      setTimeout(apply, 80); setTimeout(apply, 400);
      return r;
    };
  });
  window.addEventListener('popstate', function(){ setTimeout(apply, 80); });
  setInterval(apply, 2500);
})();
''');
  }

  Future<void> _launchExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<bool> _handleBack() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
    return false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSub?.cancel();
    _dropDebounce?.cancel();
    widget.signalHub.onLiveTarget = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final landscape = media.orientation == Orientation.landscape;
    // Portrait: pad status bar height. Landscape (immersive): pad only the
    // side notch insets so content never slides under a camera cutout.
    final padding = landscape
        ? EdgeInsets.only(
            left: media.viewPadding.left,
            right: media.viewPadding.right,
          )
        : EdgeInsets.only(top: media.viewPadding.top);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: padding,
              child: WebViewWidget(controller: _web),
            ),
            if (_spinning)
              Container(
                color: Colors.black.withValues(alpha: 0.5),
                child: const Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFFFFC24B)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
