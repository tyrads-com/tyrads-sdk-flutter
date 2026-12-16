import 'dart:collection';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:tyrads_sdk/src/acmo/core/helpers/platform.dart';
import 'package:tyrads_sdk/src/app_config.dart';
import 'package:url_launcher/url_launcher_string.dart';

class WebViewManager {
  static final WebViewManager _instance = WebViewManager._internal();
  static WebViewManager get instance => _instance;

  WebViewManager._internal();

  InAppWebViewSettings get settings => InAppWebViewSettings(
        javaScriptEnabled: true,
        javaScriptCanOpenWindowsAutomatically: true,
        allowFileAccess: true,
        allowContentAccess: true,
        mediaPlaybackRequiresUserGesture: false,
        useShouldOverrideUrlLoading: true,
        allowsInlineMediaPlayback: true,
        iframeAllowFullscreen: true,
        preferredContentMode: UserPreferredContentMode.MOBILE,
      );

  UnmodifiableListView<UserScript> get userScripts => UnmodifiableListView([
        UserScript(
          source: '''
                    window.addEventListener('message', function(event) {
                      try {
                        const message = typeof event.data === 'string'
                          ? JSON.parse(event.data)
                          : event.data;
                        if (message) {
                          if (window.flutter_inappwebview) {
                            console.error('JS Bridge Message:', message);
                            window.flutter_inappwebview.callHandler('JSInterface', JSON.stringify(message));
                          } else if (window.parent !== window) {
                            // Send to Flutter Web
                            console.error('JS Bridge Message Web:', message);
                            window.parent.postMessage({ type: 'JSInterface', payload: message }, '*');
                          }
                        }
                      } catch (error) {
                        console.error('JS Bridge error:', error);
                      }
                    });
                  ''',
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        ),
      ]);

  static const List<String> _sdkDomains = [
    'tyrads.com',
    'tyr-sdk-webapp-monorepo-v4.pages.dev',
    AcmoConfig.WEB_URL,
    AcmoConfig.STAGING_WEB_URL,
  ];

  static const List<String> _iosExternalHosts = [
    'apps.apple.com',
    'itunes.apple.com',
    'intercom.help',
  ];

  bool _matchesAnyDomain(String host, List<String> domains) {
    final normalizedHost = host.toLowerCase();
    return domains.any(
      (domain) =>
          normalizedHost == domain || normalizedHost.endsWith('.$domain'),
    );
  }

  bool _isSdkHost(String host) => _matchesAnyDomain(host, _sdkDomains);

  bool _isExternalHostOnIOS(String host) =>
      _matchesAnyDomain(host, _iosExternalHosts);

  bool _shouldAllowNavigation(Uri uri) {
    final String host = uri.host;
    if (AcmoPlatform.isIOS) {
      return (uri.scheme == 'https' || uri.scheme == 'http') &&
          !_isExternalHostOnIOS(host);
    }
    return _isSdkHost(host);
  }

  Future<NavigationActionPolicy?> shouldOverrideUrlLoading(
      InAppWebViewController controller,
      NavigationAction navigationAction) async {
    final Uri uri = navigationAction.request.url!;

    if (_shouldAllowNavigation(uri)) {
      debugPrint('[WebView] Allowing navigation: $uri');
      return NavigationActionPolicy.ALLOW;
    }

    debugPrint('[WebView] Opening external URL: $uri');
    await launchUrlString(
      uri.toString(),
      mode: LaunchMode.externalApplication,
    );
    return NavigationActionPolicy.CANCEL;
  }
}
