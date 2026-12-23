import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'firebase_options.dart';

const _webRecaptchaEnterpriseSiteKey = String.fromEnvironment(
  'FIREBASE_APP_CHECK_RECAPTCHA_ENTERPRISE_SITE_KEY',
);
const _webAppCheckDebugToken = String.fromEnvironment(
  'FIREBASE_APP_CHECK_DEBUG_TOKEN',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const Directionality(textDirection: TextDirection.ltr, child: BrandSplash()),
  );

  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } on FirebaseException catch (error) {
    debugPrint('Firebase initialization failed: ${error.code}');
  } catch (error) {
    debugPrint('Firebase initialization failed: $error');
  }

  if (firebaseReady &&
      (kIsWeb || defaultTargetPlatform == TargetPlatform.android)) {
    try {
      if (kIsWeb) {
        final WebProvider webProvider;
        if (kDebugMode) {
          if (_webAppCheckDebugToken.isEmpty) {
            throw StateError(
              'Set FIREBASE_APP_CHECK_DEBUG_TOKEN in app_check_debug.json '
              'for local Flutter Web development.',
            );
          }
          webProvider = WebDebugProvider(
            debugToken: _webAppCheckDebugToken,
          );
        } else {
          if (_webRecaptchaEnterpriseSiteKey.isEmpty) {
            throw StateError(
              'Set FIREBASE_APP_CHECK_RECAPTCHA_ENTERPRISE_SITE_KEY '
              'to the reCAPTCHA Enterprise site key for this Firebase Web App.',
            );
          }
          webProvider = ReCaptchaEnterpriseProvider(
            _webRecaptchaEnterpriseSiteKey,
          );
        }
        await FirebaseAppCheck.instance.activate(
          providerWeb: webProvider,
        );
      } else {
        await FirebaseAppCheck.instance.activate(
          providerAndroid: kDebugMode
              ? const AndroidDebugProvider()
              : const AndroidPlayIntegrityProvider(),
        );
      }
    } on FirebaseException catch (error) {
      debugPrint('Firebase App Check activation failed: ${error.code}');
    } catch (error) {
      debugPrint('Firebase App Check activation failed: $error');
    }
  }

  runApp(AiBizWiseApp(firebaseReady: firebaseReady));
}
