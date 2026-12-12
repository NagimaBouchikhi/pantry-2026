import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:pantry/blocs/favorites_cubit.dart';
import 'package:pantry/blocs/stock_cubit.dart';
import 'package:pantry/core/api_client.dart';
import 'package:pantry/core/app_bloc_observer.dart';
import 'package:pantry/data/product_repository.dart';
import 'package:pantry/router.dart';
import 'package:pantry/theme/pantry_theme.dart';
import 'package:pantry/theme/theme_mode_scope.dart';

void main() {
  Bloc.observer = AppBlocObserver();
  runApp(const PantryApp());
}

/// Racine de l'application.
///
/// Les providers sont posés **au-dessus** de `MaterialApp.router` : les
/// écrans construits par le routeur doivent les voir depuis leur contexte.
///
///  - `RepositoryProvider` porte l'accès au service. Il remplace la portée
///    écrite à la main en séance 4, avec la même limite : la dépendance n'est
///    lisible que depuis l'arbre de widgets. La séance 6 la lève ;
///  - `MultiBlocProvider` crée les cubits partagés par plusieurs écrans, et
///    les ferme quand l'application s'arrête.
///
/// Aucune donnée n'est persistée : le stock repart vide à chaque
/// rechargement. La persistance est le sujet de la séance 7.
class PantryApp extends StatefulWidget {
  const PantryApp({super.key});

  @override
  State<PantryApp> createState() => _PantryAppState();
}

class _PantryAppState extends State<PantryApp> {
  /// Le routeur est construit **une seule fois**.
  ///
  /// Le reconstruire à chaque build réinitialiserait la pile de navigation :
  /// l'écran courant reviendrait à la liste au moindre changement d'état.
  late final GoRouter _router = createRouter();

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<ProductRepository>(
      // Construit au premier accès, une fois, puis partagé.
      create: (_) => ProductRepository(createDio()),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<StockCubit>(create: (_) => StockCubit()),
          BlocProvider<FavoritesCubit>(create: (_) => FavoritesCubit()),
        ],
        child: ThemeModeScope(
          // Mode choisi dans le menu de la liste (bonus de la séance 3). Une
          // préférence d'affichage, sans règle à tester : un `ValueNotifier`
          // suffit, un cubit n'apporterait rien. `Builder` fournit un contexte
          // situé sous `ThemeModeScope`.
          child: Builder(
            builder: (context) => MaterialApp.router(
              title: 'Pantry',
              debugShowCheckedModeBanner: false,
              theme: PantryTheme.light,
              darkTheme: PantryTheme.dark,
              // `ThemeMode.system` tant que rien n'est choisi dans le menu : le
              // réglage de l'appareil décide. Les widgets ne citent aucune
              // couleur et lisent des color roles.
              themeMode: ThemeModeScope.of(context).value,
              routerConfig: _router,
            ),
          ),
        ),
      ),
    );
  }
}
