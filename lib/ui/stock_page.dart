import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:pantry/blocs/favorites_cubit.dart';
import 'package:pantry/blocs/stock_cubit.dart';
import 'package:pantry/blocs/auth_cubit.dart';
import 'package:pantry/blocs/stock_state.dart';
import 'package:pantry/models/product.dart';
import 'package:pantry/ui/widgets/product_list_tile.dart';
import 'package:pantry/ui/widgets/theme_mode_menu.dart';

/// Écran « mon stock » : recherche, liste, retrait par balayage.
///
/// L'écran ne porte plus aucune règle. Le filtre et les opérations vivent
/// dans `StockCubit` ; l'écran les déclenche par `context.read` et affiche
/// l'état par `BlocBuilder`.
///
/// Seule la liste est reconstruite quand le stock change. La barre
/// supérieure, le champ de saisie et le bouton d'action restent en place :
/// le `BlocBuilder` n'enveloppe que ce qui dépend de l'état.
class StockPage extends StatefulWidget {
  const StockPage({super.key});

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  // Le contrôleur reste dans le widget : il appartient au champ de saisie, pas
  // à l'état métier. Le cubit ne reçoit que le texte.
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _removeProduct(Product product) {
    context.read<StockCubit>().remove(product.barcode);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${product.displayName} retiré du stock')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon stock'),
        actions: [
          // Ne dépend que du nombre de favoris : ajouter un produit au stock ne
          // le reconstruit pas, et marquer un favori ne reconstruit pas la
          // liste.
          BlocSelector<FavoritesCubit, Set<String>, int>(
            selector: (favorites) => favorites.length,
            builder: (context, count) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Badge(
                label: Text('$count'),
                isLabelVisible: count > 0,
                child: const Icon(Icons.star_outline),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Saisir un produit à la main',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/add'),
          ),
          const ThemeModeMenu(),
          BlocBuilder<AuthCubit, AuthState>(
            builder:(context, state) => switch (state) {
              SignedIn(:final username) => TextButton(
                onPressed: context.read<AuthCubit>().signOut,   
                child: Text(username),
              ),
              _ => IconButton(
                tooltip: 'Se connnecter',
                icon: const Icon(Icons.login),
                onPressed: () => context.push('/login'),
              ),
            } ,
          )
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/search'),
        tooltip: 'Rechercher un produit',
        icon: const Icon(Icons.search),
        label: const Text('Rechercher'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Rechercher',
                hintText: 'Nom ou marque',
                prefixIcon: const Icon(Icons.search),
                // Ne dépend que de « le filtre est-il vide ? » : le bouton ne
                // se reconstruit pas à chaque ajout de produit.
                suffixIcon: BlocSelector<StockCubit, StockState, bool>(
                  selector: (state) => state.query.isNotEmpty,
                  builder: (context, filtering) => filtering
                      ? IconButton(
                          tooltip: 'Effacer',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchController.clear();
                            context.read<StockCubit>().filter('');
                          },
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              textInputAction: TextInputAction.search,
              onChanged: context.read<StockCubit>().filter,
            ),
          ),
          // Expanded : sans lui, le ListView reçoit une hauteur non bornée dans
          // la Column et lève l'exception vue en séance 2.
          Expanded(
            child: BlocBuilder<StockCubit, StockState>(
              builder: (context, state) {
                final results = state.visibleProducts;
                if (results.isEmpty) {
                  return _EmptyResults(query: state.query);
                }
                return ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final product = results[index];
                    return Dismissible(
                      // La clé porte l'identité de la ligne. Sans elle, la
                      // liste réutilise l'Element de la ligne retirée pour la
                      // suivante, et Flutter lève une exception.
                      key: ValueKey(product.barcode),
                      direction: DismissDirection.endToStart,
                      background: const _DismissBackground(),
                      onDismissed: (_) => _removeProduct(product),
                      child: ProductListTile(
                        product: product,
                        onTap: () =>
                            context.go('/product/${product.barcode}'),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Fond révélé pendant le balayage d'une ligne.
class _DismissBackground extends StatelessWidget {
  const _DismissBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.errorContainer,
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(right: 24),
          child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
        ),
      ),
    );
  }
}

/// Liste vide : le stock est vide, ou la recherche ne renvoie rien.
///
/// Un écran vide sans texte laisse croire à un défaut d'affichage.
class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          query.isEmpty
              ? 'Le stock est vide. Rechercher un produit pour le remplir.'
              : 'Aucun produit ne correspond à « $query ».',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
