import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:pantry/blocs/favorites_cubit.dart';
import 'package:pantry/blocs/search_bloc.dart';
import 'package:pantry/blocs/stock_cubit.dart';
import 'package:pantry/core/api_client.dart';
import 'package:pantry/data/product_repository.dart';

final getIt = GetIt.instance;

void configureDependencies() {
  getIt
    ..registerLazySingleton<Dio>(createDio)
    ..registerLazySingleton<ProductRepository>(
      () => ProductRepository(getIt<Dio>()),
    )
    //facto
    ..registerFactory<SearchBloc>(
      () => SearchBloc(getIt<ProductRepository>()),
    )
    ///signeleto
    ..registerLazySingleton<StockCubit>(StockCubit.new)
    ..registerLazySingleton<FavoritesCubit>(FavoritesCubit.new);
}
