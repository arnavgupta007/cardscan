import 'package:flutter/foundation.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis_auth/googleapis_auth.dart' as google_auth;

/// Paste the OAuth 2.0 Web application client ID from Google Auth Platform
/// > Clients here. Android needs this value as its serverClientId.
const String kGoogleWebClientId =
    '977837055370-2u3h4unkkisuicj0l330qn6flddlu64q.apps.googleusercontent.com';

const List<String> kDriveFileScopes = <String>[
  'https://www.googleapis.com/auth/drive.file',
];

class SignedInUser {
  const SignedInUser({
    required this.name,
    required this.email,
    required this.photoUrl,
  });

  final String name;
  final String email;
  final String? photoUrl;
}

/// Owns Google authentication and the separately requested Drive permission.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  Future<void>? _initialization;
  GoogleSignInAccount? _currentAccount;

  SignedInUser? get currentUser =>
      _currentAccount == null ? null : _asUser(_currentAccount!);

  Future<void> initialize() => _initialization ??= _googleSignIn.initialize(
    serverClientId: kGoogleWebClientId,
  );

  Future<SignedInUser> signIn() async {
    await initialize();
    try {
      _currentAccount = await _googleSignIn.authenticate();
      return _asUser(_currentAccount!);
    } on GoogleSignInException catch (error) {
      throw AuthFailure(_friendlyError(error));
    } catch (error) {
      throw AuthFailure(_friendlyUnknownError(error));
    }
  }

  Future<void> signOut() async {
    await initialize();
    await _googleSignIn.signOut();
    _currentAccount = null;
  }

  /// Tries Credential Manager's lightweight restore without showing UI.
  Future<SignedInUser?> signInSilently() async {
    await initialize();
    try {
      final pending = _googleSignIn.attemptLightweightAuthentication();
      if (pending == null) return null;
      final account = await pending;
      _currentAccount = account;
      return account == null ? null : _asUser(account);
    } on GoogleSignInException catch (error) {
      // No previous session is a normal result. Other errors are shown by
      // LoginScreen so the user can retry with the interactive flow.
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      throw AuthFailure(_friendlyError(error));
    }
  }

  /// Gets a googleapis AuthClient for the app's own Drive files.
  /// Call this from a user action when Step 7 starts using Sheets/Drive.
  Future<google_auth.AuthClient> authenticatedClient() async {
    await initialize();
    final account = _currentAccount;
    if (account == null) {
      throw const AuthFailure('Sign in before connecting Google Drive.');
    }

    try {
      // authorizationForScopes silently obtains a current token for scopes
      // that were already granted. Only request consent if the scope is new.
      final existing = await account.authorizationClient.authorizationForScopes(
        kDriveFileScopes,
      );
      final authorization =
          existing ??
          await account.authorizationClient.authorizeScopes(kDriveFileScopes);
      return authorization.authClient(scopes: kDriveFileScopes);
    } on GoogleSignInException catch (error) {
      throw AuthFailure(_friendlyError(error));
    }
  }

  SignedInUser _asUser(GoogleSignInAccount account) => SignedInUser(
    name: account.displayName?.trim().isNotEmpty == true
        ? account.displayName!.trim()
        : account.email,
    email: account.email,
    photoUrl: account.photoUrl,
  );

  String _friendlyError(GoogleSignInException error) {
    final description = error.description?.toLowerCase() ?? '';
    if (error.code == GoogleSignInExceptionCode.canceled) {
      if (description.contains('developer_error') ||
          description.contains('10') ||
          description.contains('configuration')) {
        return 'Google Sign-In configuration is incorrect. Check the Android package name, SHA-1, and Web client ID.';
      }
      if (description.contains('access_blocked') ||
          description.contains('test user')) {
        return 'This account is not allowed to use the test app. Add it under Google Auth Platform → Audience → Test users.';
      }
      return 'Sign-in was cancelled. You can try again whenever you’re ready.';
    }
    if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
        error.code == GoogleSignInExceptionCode.providerConfigurationError) {
      return 'Google Sign-In is not configured correctly. Check your OAuth client IDs, package name, and SHA-1.';
    }
    if (description.contains('network') ||
        description.contains('internet') ||
        description.contains('unavailable')) {
      return 'Could not connect to Google. Check your internet connection and try again.';
    }
    if (description.contains('access_blocked') ||
        description.contains('not verified') ||
        description.contains('test user')) {
      return 'This app is in testing. Add your Google account under Google Auth Platform → Audience → Test users.';
    }
    if (kDebugMode) {
      return 'Google sign-in failed (${error.code.name}): '
          '${error.description ?? 'The Android sign-in provider gave no details.'}';
    }
    return 'Google sign-in could not be completed. Please try again.';
  }

  String _friendlyUnknownError(Object error) {
    final message = error.toString().toLowerCase();
    if (message.contains('socket') || message.contains('network')) {
      return 'Could not connect to Google. Check your internet connection and try again.';
    }
    if (message.contains('developer_error') ||
        message.contains('status code: 10')) {
      return 'Google Sign-In configuration is incorrect. Check the Android package name, SHA-1, and Web client ID.';
    }
    if (kDebugMode) {
      return 'Google sign-in failed (${error.runtimeType}): $error';
    }
    return 'Google sign-in could not be completed. Please try again.';
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
