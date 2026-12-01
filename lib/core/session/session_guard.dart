import 'dart:developer';

import 'package:app/helpers/cache_helper.dart';
import 'package:app/network/dio_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Global navigator key. Lives here (not in main.dart) so both the UI layer
/// and non-widget code — the startup profile fetch, the API/cubit layer — can
/// drive navigation back to the login screen when the session dies, without an
/// import cycle through main.dart.
final GlobalKey<NavigatorState> globalNavigatorKey = GlobalKey<NavigatorState>();

/// Wipe the stored customer session: dead/expired JWT, cached profile and
/// biometric opt-in. Keeps the phone number for convenience but drops the
/// password so biometric can't bypass a required OTP login.
Future<void> clearCustomerSession() async {
  await CacheHelper.removeKey(key: 'access_token');
  await CacheHelper.setBool(key: 'is_logged_in', value: false);
  await CacheHelper.removeKey(key: 'last_app_activity_at');
  await CacheHelper.removeKey(key: 'cached_user_json');
  await CacheHelper.setBool(key: 'can_use_biometric', value: false);
  try {
    const storage = FlutterSecureStorage();
    await storage.delete(key: 'password');
  } catch (_) {}
  DioHelper.init();
}

bool _redirecting = false;

/// Clear the session and force the app back to the login screen.
///
/// Safe to call from background callbacks (e.g. the startup `/me` fetch that
/// resolves after the first frame): it waits briefly for the navigator to
/// mount and de-dupes concurrent calls so we never stack multiple login
/// screens. This is what stops a customer with an expired token from being
/// left on an empty home screen showing N/A everywhere.
Future<void> forceLogoutToLogin() async {
  await clearCustomerSession();

  if (_redirecting) return;
  _redirecting = true;
  try {
    for (var attempt = 0; attempt < 20; attempt++) {
      final navigator = globalNavigatorKey.currentState;
      if (navigator != null) {
        navigator.pushNamedAndRemoveUntil('/login', (route) => false);
        return;
      }
      // Navigator not mounted yet (fetch beat the first frame); retry shortly.
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    log('forceLogoutToLogin: navigator never became available');
  } finally {
    _redirecting = false;
  }
}
