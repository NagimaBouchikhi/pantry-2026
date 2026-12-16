import 'package:injectable/injectable.dart';

// Garde en mémoire les jetons de la session ouverte.
@lazySingleton
class TokenStore {
  String? _accessToken;
  String? _refreshToken;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  bool get isSignedIn => _accessToken != null;

  void save({required String accessToken, String? refreshToken}) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  void clear() {
    _accessToken = null;
    _refreshToken = null;
  }
}
