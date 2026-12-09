import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:pantry/blocs/search_bloc.dart';
import 'package:pantry/blocs/search_event.dart';
import 'package:pantry/blocs/search_state.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/product_repository.dart';
import 'package:pantry/models/product.dart';
import 'package:pantry/ui/widgets/product_image.dart';

/// Écran de recherche sur le service.
/// SearchPage CRÉE le cubit il vit et meurt avec l'écran.

class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SearchBloc(context.read<ProductRepository>()),

      child: const _SearchView(),
    );
  }
}

class _SearchView extends StatefulWidget {
  const _SearchView();

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _termsChanged(String terms) {
    context.read<SearchBloc>().add(SearchTermsChanged(terms));
  }

  void _pageRequested(int page) {
    context.read<SearchBloc>().add(SearchPageRequested(page));
  }

  void _completeAndAdd(Product product) {
    unawaited(context.push('/add', extra: product));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rechercher un produit')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Nom, marque ou code-barres',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Rechercher',
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => _termsChanged(_controller.text),
                ),
              ),
              textInputAction: TextInputAction.search,
              onChanged: _termsChanged,
              onSubmitted: _termsChanged,
            ),
          ),
          // Le BlocBuilder entoure sltm ce qui dépend de l'état.
          Expanded(
            child: BlocBuilder<SearchBloc, SearchState>(
              builder: (context, state) => _body(state),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(SearchState state) {
    return switch (state) {
      SearchLoading() => const Center(child: CircularProgressIndicator()),
      SearchEmpty(:final isInitial, :final terms) => _Message(
        icon: isInitial ? Icons.search : Icons.sentiment_dissatisfied,
        text: isInitial
            ? 'Saisir un nom, une marque ou un code-barres.'
            : 'Aucun produit ne correspond à « $terms ».',
      ),
      SearchError(:final failure) => _Message(
        icon: Icons.cloud_off,
        text: _messageFor(failure),
        onRetry: () => _termsChanged(_controller.text),
      ),
      SearchData(:final page) => _Results(
        page: page,
        onTap: _completeAndAdd,
        onPage: _pageRequested,
      ),
    };
  }

  String _messageFor(ApiFailure failure) {
    return switch (failure) {
      NetworkUnreachable() =>
        'Service injoignable. Vérifier la connexion, puis réessayer.',
      RequestTimeout() => 'Le service met trop de temps à répondre.',
      RateLimited(:final retryAfter) =>
        retryAfter == null
            ? 'Trop de requêtes. Réessayer dans un instant.'
            : 'Trop de requêtes. Réessayer dans ${retryAfter.inSeconds} s.',
      Unauthorized() => 'Session expirée. Il faudra se reconnecter.',
      ServerFailure(:final statusCode) =>
        'Le service a répondu par une erreur ($statusCode).',
      MalformedResponse() => 'Réponse illisible du service.',
    };
  }
}

/// Liste de res et pagi .
class _Results extends StatelessWidget {
  const _Results({
    required this.page,
    required this.onTap,
    required this.onPage,
  });

  final ProductPage page;
  final ValueChanged<Product> onTap;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paginated = page.count > page.pageSize;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              page.count == 1 ? '1 résultat' : '${page.count} résultats',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: page.products.length,
            itemBuilder: (context, index) {
              final product = page.products[index];
              return ListTile(
                leading: ProductImage(
                  imageUrl: product.imageUrl,
                  initial: product.initial,
                  size: 48,
                ),
                title: Text(
                  product.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    if (product.brand != null) product.brand!,
                    if (product.quantity != null) product.quantity!,
                    product.barcode,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.add_circle_outline),
                onTap: () => onTap(product),
              );
            },
          ),
        ),
        if (paginated)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: page.page > 1 ? () => onPage(page.page - 1) : null,
                  child: const Text('Précédents'),
                ),
                Text('Page ${page.page}'),
                TextButton(
                  onPressed: page.hasMore ? () => onPage(page.page + 1) : null,
                  child: const Text('Suivants'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              FilledButton.tonal(
                onPressed: onRetry,
                child: const Text('Réessayer'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
