import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:pantry/blocs/favorites_cubit.dart';
import 'package:pantry/blocs/stock_cubit.dart';
import 'package:pantry/blocs/auth_cubit.dart';
import 'package:pantry/blocs/stock_state.dart';
import 'package:pantry/core/app_bloc_observer.dart';
import 'package:pantry/injection.dart';
import 'package:pantry/router.dart';
import 'package:pantry/theme/pantry_theme.dart';
import 'package:pantry/theme/theme_mode_scope.dart';

void main() {
  // Trace dans la console chaque événement et chaque changement d'état, de
  // tous les blocs et cubits de l'application.
  Bloc.observer = const AppBlocObserver();
  configureDependencies();
  runApp(const PantryApp());
}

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
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>(create: (_) => getIt<AuthCubit>()),
        BlocProvider<StockCubit>(create: (_) => getIt<StockCubit>()),
        BlocProvider<FavoritesCubit>(create: (_) => getIt<FavoritesCubit>()),
      ],
      // Un produit retiré du stock quitte aussi les favoris. Ni l'un ni
      // l'autre cubit ne connaît l'autre : la règle vit dans un listener,
      // qui réagit à un changement sans rien construire.
      child: BlocListener<StockCubit, StockState>(
        listenWhen: (previous, current) =>
            current.products.length < previous.products.length,
        listener: (context, state) => context.read<FavoritesCubit>().retainOnly(
          {for (final p in state.products) p.barcode},
        ),
        child: ThemeModeScope(
          // Mode choisi dans le menu de la liste (bonus de la séance 3). Une
          // préférence d'affichage, sans règle à tester : un `ValueNotifier`
          // suffit, un cubit n'apporterait rien. `Builder` fournit un
          // contexte situé sous `ThemeModeScope`.
          child: Builder(
            builder: (context) => MaterialApp.router(
              title: 'Pantry',
              debugShowCheckedModeBanner: false,
              theme: PantryTheme.light,
              darkTheme: PantryTheme.dark,
              // `ThemeMode.system` tant que rien n'est choisi dans le menu :
              // le réglage de l'appareil décide. Les widgets ne citent aucune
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
