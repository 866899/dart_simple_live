import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:simple_live_app/app/log.dart';
import 'package:simple_live_app/models/db/account.dart';
import 'package:simple_live_app/services/platform_service.dart';

class DouyuWebLoginController extends GetxController {
  Account account = Get.arguments;
  InAppWebViewController? webViewController;
  final CookieManager cookieManager = CookieManager.instance();

  /// 防止多次 onLoadStop 并发触发登录
  bool _loggingIn = false;

  void onWebViewCreated(InAppWebViewController controller) {
    webViewController = controller;
    webViewController!.loadUrl(
      urlRequest: URLRequest(
        url: WebUri("https://passport.douyu.com/index/login?type=login&client_id=1"),
      ),
    );
  }

  Future<void> onLoadStop(InAppWebViewController controller, Uri? uri) async {
    if (uri == null) {
      return;
    }
    // 登录成功后 passport 会跳转回斗鱼主站
    if (uri.host == "www.douyu.com" || uri.host == "m.douyu.com") {
      await logined();
    }
  }

  Future<bool> logined() async {
    if (_loggingIn) {
      return false;
    }
    _loggingIn = true;
    try {
      var cookies = await cookieManager.getCookies(url: WebUri("https://www.douyu.com"));
      if (cookies.isEmpty) {
        return false;
      }
      var cookieStr = cookies.map((e) => "${e.name}=${e.value}").join("; ");
      var dyDid = _pickCookie(cookieStr, "dy_did");
      var ltp0 = _pickCookie(cookieStr, "LTP0");
      var uid = _pickCookie(cookieStr, "acf_uid");
      // 尚未完成登录，继续停留在登录页
      if (uid.isEmpty) {
        return false;
      }
      Log.i("douyu web login cookies: ${cookies.map((e) => e.name).join(", ")}");
      final credentialMap = <String, dynamic>{'cookie': cookieStr};
      if (dyDid.isNotEmpty) {
        credentialMap['dy_did'] = dyDid;
      }
      if (ltp0.isNotEmpty) {
        credentialMap['LTP0'] = ltp0;
      }
      var res = await PlatformService.instance.accountLogin(
        account.copyWith(credential: jsonEncode(credentialMap)),
      );
      if (!res) {
        SmartDialog.showToast('斗鱼登录失败，请重试');
        return false;
      }
      Get.back();
      return true;
    } catch (e) {
      Log.logPrint(e);
      return false;
    } finally {
      _loggingIn = false;
    }
  }

  String _pickCookie(String cookie, String key) {
    for (final pair in cookie.split(';')) {
      final p = pair.trim();
      if (p.startsWith("$key=")) {
        return p.substring(key.length + 1);
      }
    }
    return '';
  }
}
