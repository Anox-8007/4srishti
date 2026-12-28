import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import 'google_config.dart';

class SignInCancelled implements Exception {}

class SignInException implements Exception {
  final String message;
  SignInException(this.message);
  @override
  String toString() => message;
}

/// Getting access to the app's Drive folder. Replaced by a fake in tests.
abstract class DriveAuth {
  Future<void> init();

  /// Shows Google's account picker. [email] is empty on the web, where Google
  /// only tells it once Drive is asked.
  Future<({String token, String email, String name})> signIn();

  /// A token for [email] without showing anything, or null if Google wants a tap.
  Future<String?> quietToken(String email);

  /// A token for [email], showing Google's window if needed. On the web it must
  /// be called straight from a tap, or the browser blocks the window.
  Future<String> askToken(String email);

  Future<void> dropToken(String token);
  Future<void> signOut();
}

class GoogleDriveAuth implements DriveAuth {
  Future<void>? _init;

  @override
  Future<void> init() async {
    try {
      _init ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? googleWebClientId : null,
        serverClientId: kIsWeb ? null : googleWebClientId,
      );
      // The web plugin waits for ever if Google's script can't be reached.
      await _init!.timeout(const Duration(seconds: 15));
    } catch (_) {
      if (!kIsWeb) _init = null; // the web plugin can only start once
      rethrow;
    }
  }

  Future<String?> _token(String email, {required bool ask}) async {
    final data = await GoogleSignInPlatform.instance.clientAuthorizationTokensForScopes(
      ClientAuthorizationTokensForScopesParameters(
        request: AuthorizationRequestDetails(
          scopes: const [driveScope],
          userId: null,
          // The web takes no email; the account is checked after the sign-in.
          email: kIsWeb || email.isEmpty ? null : email,
          promptIfUnauthorized: ask,
        ),
      ),
    );
    return data?.accessToken;
  }

  Future<T> _friendly<T>(Future<T> Function() task) async {
    try {
      return await task();
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in: $e');
      throw switch (e.code) {
        GoogleSignInExceptionCode.canceled || GoogleSignInExceptionCode.interrupted => SignInCancelled(),
        GoogleSignInExceptionCode.uiUnavailable =>
          SignInException('The Google window couldn\'t open. Allow pop-ups for this site and try again.'),
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          SignInException('Google sign-in isn\'t set up correctly for this app yet.\n(${e.description ?? e.code.name})'),
        _ => SignInException(
            'Google sign-in didn\'t work. Check the internet connection and try again.\n(${e.description ?? e.code.name})'),
      };
    }
  }

  @override
  Future<({String token, String email, String name})> signIn() => _friendly(() async {
        await init();
        var email = '', name = '';
        if (!kIsWeb) {
          final user = await GoogleSignIn.instance.authenticate(scopeHint: const [driveScope]);
          email = user.email;
          name = user.displayName ?? '';
        }
        return (token: await _asked(email), email: email, name: name);
      });

  Future<String> _asked(String email) async {
    final token = await _token(email, ask: true);
    if (token == null) throw SignInException('Google didn\'t give access to Drive. Try again and press Allow.');
    return token;
  }

  @override
  Future<String?> quietToken(String email) async {
    try {
      await init();
      return await _token(email, ask: false);
    } on GoogleSignInException catch (e) {
      debugPrint('Google token: $e');
      return null;
    }
  }

  @override
  Future<String> askToken(String email) => _friendly(() async {
        await init();
        return _asked(email);
      });

  @override
  Future<void> dropToken(String token) =>
      GoogleSignInPlatform.instance.clearAuthorizationToken(ClearAuthorizationTokenParams(accessToken: token));

  @override
  Future<void> signOut() async {
    await init();
    await GoogleSignIn.instance.signOut();
  }
}
