import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:pantry/core/api_client.dart';
import 'package:pantry/data/auth_interceptor.dart';
import 'package:pantry/data/token_store.dart';

@module
abstract class NetworkModule {
  @lazySingleton
  Dio dio(TokenStore tokenStore) => 
  createDio(authInterceptor: AuthInterceptor(tokenStore));
}
