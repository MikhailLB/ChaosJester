import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../conduit/agent_client.dart';
import '../conduit/net_sensor.dart';
import '../conduit/signal_relay.dart';
import '../conduit/vault_keeper.dart';
import '../theme.dart';
import 'offline_stage.dart';

// ============================================================
// PORTAL STAGE — full-screen WebView (gray experience)
// ============================================================
// Immersive shell that loads the verdict target. Carries the same
// device User-Agent as the http client, supports uploads, third
// party cookies and video autoplay, and survives redirect loops.
// Connectivity drops route to the OfflineStage after a short
// debounce so transient VPN flaps don't flash the error screen.
// ============================================================

/// Touch point for the deferred import warm-up. Kept intentionally light.
Future<void> warmPortalEngine() async {}

class PortalStage extends StatefulWidget {
  const PortalStage({
    super.key,
    required this.target,
    required this.vault,
    required this.relay,
    required this.sensor,
  });

  final String target;
  final VaultKeeper vault;
  final SignalRelay relay;
  final NetSensor sensor;

  @override
  State<PortalStage> createState() => _PortalStageState();
}

class _PortalStageState extends State<PortalStage>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _busy = true;
  bool _routedOffline = false;

  StreamSubscription<List<ConnectivityResult>>? _transportSub;
  Timer? _offlineDebounce;

  String? _lastMainUrl;
  int _redirectRetries = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _goImmersive();

    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(netAgent.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _busy = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _busy = false);
            _redirectRetries = 0;
            _stripSafeAreas();
            _liftInputsOverKeyboard();
          },
          onWebResourceError: _onWebError,
          onHttpError: (_) {},
          onNavigationRequest: _onNavRequest,
        ),
      );

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.target));

    widget.relay.onOpenTarget = (url) {
      if (mounted) _web.loadRequest(Uri.parse(url));
    };

    _transportSub = widget.sensor.transportStream.listen((transports) {
      if (!NetSensor.allDown(transports)) {
        _offlineDebounce?.cancel();
        return;
      }
      _offlineDebounce?.cancel();
      _offlineDebounce = Timer(
        const Duration(milliseconds: 700),
        _routeOffline,
      );
    });
  }

  void _goImmersive() =>
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _goImmersive();
  }

  void _onWebError(WebResourceError error) {
    if (error.isForMainFrame != true) return;
    final blurb = error.description.toLowerCase();

    final redirectLoop = blurb.contains('too_many_redirects') ||
        blurb.contains('too many redirects') ||
        error.errorCode == -1007 ||
        error.errorCode == -9;
    if (redirectLoop && _lastMainUrl != null && _redirectRetries < 3) {
      _redirectRetries++;
      _web.loadRequest(Uri.parse(_lastMainUrl!));
      return;
    }

    // Cover the native error page with our spinner straight away.
    if (mounted) setState(() => _busy = true);

    final dnsOrDrop = blurb.contains('name_not_resolved') ||
        blurb.contains('internet_disconnected') ||
        blurb.contains('network_changed') ||
        error.errorCode == -105 ||
        error.errorCode == -106 ||
        error.errorCode == -21;

    if (dnsOrDrop) {
      _routeOffline();
    } else {
      _routeOfflineIfDown();
    }
  }

  FutureOr<NavigationDecision> _onNavRequest(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;

    const inApp = {'http', 'https', 'about', 'data', 'blob'};
    if (inApp.contains(uri.scheme)) {
      if (request.isMainFrame) _lastMainUrl = request.url;
      return NavigationDecision.navigate;
    }

    _launchOutside(uri);
    return NavigationDecision.prevent;
  }

  Future<void> _routeOfflineIfDown() async {
    if (_routedOffline) return;
    final online = await widget.sensor.online();
    if (online || !mounted) return;
    _routeOffline();
  }

  void _routeOffline() async {
    if (_routedOffline || !mounted) return;
    _routedOffline = true;
    final current = await _web.currentUrl() ?? widget.target;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineStage(
          onRetryBuild: (_) => PortalStage(
            target: current,
            vault: widget.vault,
            relay: widget.relay,
            sensor: widget.sensor,
          ),
        ),
      ),
    );
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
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

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        allowMultiple: params.mode == FileSelectorMode.openMultiple,
        type: FileType.any,
      );
      if (picked == null) return const [];
      return picked.files
          .where((f) => f.path != null)
          .map((f) => Uri.file(f.path!).toString())
          .toList();
    } catch (_) {
      return const [];
    }
  }

  void _liftInputsOverKeyboard() {
    _web.runJavaScript('''
(function(){
  if (window.__cjLift) return;
  window.__cjLift = true;
  function editable(el){
    return el && (el.tagName==='INPUT' || el.tagName==='TEXTAREA' || el.isContentEditable);
  }
  function pull(){
    var el = document.activeElement;
    if (!editable(el)) return;
    el.scrollIntoView({ behavior:'auto', block:'nearest' });
  }
  document.addEventListener('focusin', function(e){
    if (editable(e.target)) setTimeout(pull, 350);
  });
  if (window.visualViewport){
    var last = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function(){
      var h = window.visualViewport.height;
      if (h < last) setTimeout(pull, 120);
      last = h;
    });
  }
})();
''');
  }

  void _stripSafeAreas() {
    _web.runJavaScript(r'''
(function(){
  if (window.__cjStrip) return;
  window.__cjStrip = true;
  var ID = '__cjStripCss';
  var CSS = ':root{'
    + '--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'
    + '--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'
    + '--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    + '}'
    + 'html,body,#app,#root,#__nuxt,#__layout{padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){
    if (!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }
  function apply(){
    if (kbOpen()) return;
    var head = document.head || document.documentElement;
    if (!head) return;
    var meta = document.querySelector('meta[name="viewport"]');
    if (meta && !/viewport-fit\s*=\s*contain/i.test(meta.getAttribute('content')||'')){
      var c = (meta.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      meta.setAttribute('content', c + (c ? ', ' : '') + 'viewport-fit=contain');
    }
    var s = document.getElementById(ID);
    if (!s){ s = document.createElement('style'); s.id = ID; head.appendChild(s); }
    if (s.textContent !== CSS) s.textContent = CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var orig = history[fn];
    history[fn] = function(){ var r = orig.apply(this, arguments); setTimeout(apply, 90); return r; };
  });
  window.addEventListener('popstate', function(){ setTimeout(apply, 90); });
  setInterval(apply, 3000);
})();
''');
  }

  Future<void> _launchOutside(Uri uri) async {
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
    _offlineDebounce?.cancel();
    _transportSub?.cancel();
    widget.relay.onOpenTarget = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final pad = MediaQuery.of(context).viewPadding;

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
              padding: landscape
                  ? EdgeInsets.only(left: pad.left, right: pad.right)
                  : EdgeInsets.only(top: pad.top),
              child: WebViewWidget(controller: _web),
            ),
            if (_busy)
              const ColoredBox(
                color: Colors.black,
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(JesterColors.gold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
