import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/auth_repository.dart';
import 'package:pantry/data/token_store.dart';

sealed class AuthState {
  const AuthState();
}

final class SignedOut extends AuthState {
  const SignedOut({this.failure});
  final ApiFailure? failure;
}

final class SigningIn extends AuthState {
  const SigningIn();
}

final class SignedIn extends AuthState {
  const SignedIn(this.username);
  final String username;

}

@lazySingleton
class AuthCubit extends Cubit<AuthState> {

  AuthCubit(this._repository, this._tokenStore) : super(const SignedOut());

  final AuthRepository _repository;
  final TokenStore _tokenStore;

  Future<void> signIn(String username, String password) async {

    emit(const SigningIn());
    try {
      final tokens = await _repository.login(
        username: username,
        password: password,
      );
      _tokenStore.save(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken
      );
      emit(SignedIn(username));
    } on ApiFailure catch (failure) {
      emit(SignedOut(failure: failure)) ;
    }
  }

  void signOut() {
    _tokenStore.clear();
    emit(const SignedOut());
  }
}