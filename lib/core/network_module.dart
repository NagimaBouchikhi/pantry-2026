import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:pantry/core/api_client.dart';

@module
abstract class NetworkModule {
  @lazySingleton
  Dio get dio => createDio();
}
