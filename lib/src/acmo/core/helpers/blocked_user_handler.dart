import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:tyrads_sdk/src/acmo/core/constants/key_names.dart';
import 'package:tyrads_sdk/src/acmo/core/extensions/colors.dart';
import 'package:tyrads_sdk/src/acmo/core/helpers/colors.dart';
import 'package:tyrads_sdk/src/acmo/core/input_models/init/init.dart';
import 'package:tyrads_sdk/src/acmo/modules/tracking/activities.dart';
import 'package:tyrads_sdk/tyrads_sdk.dart';

class BlockedUserHandler {
  BlockedUserHandler._();

  static bool handle(dynamic responseData, String? userID) {
    try {
      final Map<String, dynamic> dataMap = responseData is Map<String, dynamic>
          ? responseData
          : (responseData is Map
              ? Map<String, dynamic>.from(responseData)
              : {});
      final payload = dataMap['data'] is Map ? dataMap['data'] as Map : {};
      final rawToken = payload['token']?.toString() ?? '';
      print("raw token $rawToken");

      if (rawToken.isNotEmpty) {
        print("in handle method try after token if check");
        final sdk = Tyrads.instance;
        sdk.isBlocked = true;
        sdk.token = rawToken;
        sdk.prefs.setString(AcmoKeyNames.TOKEN, sdk.token);

        sdk.publisherUserID = (userID != null && userID.isNotEmpty)
            ? userID
            : (sdk.prefs.getString(AcmoKeyNames.USER_ID) ?? '');
        if (sdk.publisherUserID.isNotEmpty) {
          sdk.prefs.setString(AcmoKeyNames.USER_ID, sdk.publisherUserID);
        }

        sdk.newUser = false;
        final colors = extractColorsFromToken(sdk.token);

        sdk.loginData = AcmoInitModel(
          code: 403,
          message: dataMap['message']?.toString() ?? '',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          responseTime: 0,
          data: Data(
            token: sdk.token,
            accountInfo:
                AccountInfo(id: 0, publisherUserId: sdk.publisherUserID),
            appInfo: AppInfo(
              headerColor: colors['headerColor'] ?? '',
              mainColor: colors['mainColor'] ?? '',
              premiumColor: colors['premiumColor'] ?? '',
            ),
          ),
        );

        sdk.track(TyradsActivity.initialized);
        sdk.isLoginSuccessful = true;
        print("${sdk.isLoginSuccessful} login in blocked user case");
        debugPrint(
            "[Tyrads SDK] Handled blocked user (403), token stored for webview.");
        return true;
      }
    } catch (e) {
      debugPrint("[Tyrads SDK] Error handling blocked user: $e");
    }
    return false;
  }

  static Map<String, String> extractColorsFromToken(String jwtToken) {
    final sdk = Tyrads.instance;
    String headerColor = '#000F1E';
    String mainColor = '#2CB388';
    String premiumColor = '#02B5BE';

    try {
      final parts = jwtToken.split('.');
      if (parts.length >= 2) {
        final payloadString =
            utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
        final dynamic decoded = jsonDecode(payloadString);
        if (decoded is Map) {
          final publisherApp = decoded['data']?['publisherApp'];
          if (publisherApp is Map) {
            if (publisherApp['mainColor'] != null) {
              mainColor = publisherApp['mainColor'].toString();
            }
            if (publisherApp['headerColor'] != null) {
              headerColor = publisherApp['headerColor'].toString();
            }
            if (publisherApp['premiumColor'] != null) {
              premiumColor = publisherApp['premiumColor'].toString();
            }
          }
        }
      }
    } catch (e) {
      debugPrint("[Tyrads SDK] Failed to extract colors from token: $e");
    }

    sdk.colorMain = mainColor.toColor() ?? const Color(0xff2CB388);
    sdk.colorHeaderBg = headerColor.toColor() ?? const Color(0xff000F1E);
    sdk.colorHeaderFg = acmoGetFontColorForBackground(sdk.colorHeaderBg);
    sdk.colorPremium = premiumColor.toColor() ?? const Color(0xff02B5BE);
    sdk.colorPremiumFg = acmoGetFontColorForBackground(sdk.colorPremium);

    return {
      'headerColor': headerColor,
      'mainColor': mainColor,
      'premiumColor': premiumColor,
    };
  }
}
