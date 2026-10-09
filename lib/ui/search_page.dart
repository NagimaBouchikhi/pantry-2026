import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:pantry/blocs/search_state.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/product_repository.dart';
import 'package:pantry/models/product.dart';
import 'package:pantry/ui/widgets/product_image.dart';

/// Écran de recherche sur le service.
///
/// La saisie est interprétée : une saisie faite uniquement de chiffres est un
/// code-barres et part en lecture directe, le reste part en recherche plein
/// texte. Le scan de la séance 8 remplira ce même champ.
///
/// La longueur n'est pas vérifiée ici. C'est le service qui juge un code
/// valide, et `123` doit lui parvenir pour qu'il réponde `200` avec
/// `status: 0` : filtrer en amont masquerait le cas que l'écran doit savoir
/// traiter.
///
/// Un résultat touché ouvre le formulaire d'ajout, qui écrit lui-même dans le
/// stock : l'écran n'attend aucune valeur en retour.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();

  SearchState _state = const SearchEmpty();

  /// Jeton de la requête en cours.
  ///
  /// Rien n'annule un `Future` : sans ce jeton, une recherche lancée puis
  /// remplacée continue jusqu'au bout, et sa réponse peut écraser celle de la
  /// requête suivante si elle arrive après. L'annulation est explicite.
  CancelToken? _inFlight;

  static final _barcodePattern = RegExp(r'^\d+$');

  @override
  void dispose() {
    // La requête en cours n'a plus de destinataire : la laisser vivre
    // consommerait du réseau pour un écran détruit.
    _inFlight?.cancel('écran quitté');
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search({int page = 1}) async {
    final terms = _controller.text.trim();

    // L'annulation précède tout retour anticipé : une saisie vidée pendant
    // une requête ne doit pas voir revenir la réponse de cette requête.
    // Remettre `_inFlight` à `null` écarte aussi une réponse déjà arrivée,
    // que l'annulation ne peut plus arrêter.
    _inFlight?.cancel('nouvelle recherche');
    _inFlight = null;
    if (terms.isEmpty) {
      setState(() => _state = const SearchEmpty());
      return;
    }

    final cancelToken = CancelToken();
    _inFlight = cancelToken;

    // Le repository est lu avant toute attente : après un `await`, le
    // `BuildContext` n'est plus garanti valide.
    final repository = context.read<ProductRepository>();
    setState(() => _state = const SearchLoading());

    try {
      final state = _barcodePattern.hasMatch(terms)
          ? await _byBarcode(repository, terms, cancelToken)
          : await _byTerms(repository, terms, page, cancelToken);

      // Le widget peut avoir été démonté pendant l'attente, et une requête
      // remplacée ne doit pas écraser l'état de celle qui lui a succédé.
      if (!mounted || cancelToken != _inFlight) {
        return;
      }
      setState(() => _state = state);
    } on ApiFailure catch (failure) {
      if (!mounted || cancelToken != _inFlight) {
        return;
      }
      setState(() => _state = SearchError(failure: failure));
    } on DioException catch (error) {
      // Seule l'annulation remonte sous cette forme : elle est délibérée et
      // n'a pas à produire d'écran d'erreur.
      if (!CancelToken.isCancel(error)) {
        rethrow;
      }
    }
  }

  Future<SearchState> _byBarcode(
    ProductRepository repository,
    String barcode,
    CancelToken token,
  ) async {
    final product = await repository.fetchByBarcode(
      barcode,
      cancelToken: token,
    );
    if (product == null) {
      return SearchEmpty(terms: barcode);
    }
    return SearchData(
      page: ProductPage(products: [product], count: 1, page: 1, pageSize: 1),
    );
  }

  Future<SearchState> _byTerms(
    ProductRepository repository,
    String terms,
    int page,
    CancelToken token,
  ) async {
    final results = await repository.search(
      terms,
      page: page,
      cancelToken: token,
    );
    if (results.products.isEmpty) {
      return SearchEmpty(terms: terms);
    }
    return SearchData(page: results);
  }

  /// Ouvre le formulaire pour compléter la fiche trouvée.
  ///
  /// Rien n'est attendu en retour : le formulaire écrit lui-même dans la
  /// portée, puis rejoint le stock. Attendre une valeur supposerait que cet
  /// écran survive à l'aller-retour, ce qui n'est pas garanti : selon le
  /// chemin emprunté, `go_router` reconstruit la pile et démonte la recherche.
  void _completeAndAdd(Product product) {
    // La date de péremption est ce que le service ne peut pas connaître : elle
    // appartient à l'exemplaire détenu, pas au produit.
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
                  onPressed: _search,
                ),
              ),
              textInputAction: TextInputAction.search,
              // La recherche part à la validation, et non à chaque frappe :
              // une requête par caractère saturerait le service. Le debounce
              // qui permet la recherche au fil de la saisie est le sujet de la
              // séance 5.
              onSubmitted: (_) => _search(),
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  /// Un cas par état, et le compilateur vérifie qu'aucun n'est oublié.
  Widget _body() {
    return switch (_state) {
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
        onRetry: _search,
      ),
      SearchData(:final page) => _Results(
        page: page,
        onTap: _completeAndAdd,
        onPage: (number) => _search(page: number),
      ),
    };
  }

  /// Traduction d'une panne en phrase lisible.
  ///
  /// La traduction appartient à l'interface, et non au repository : la couche
  /// de données nomme la panne, l'écran choisit la phrase affichée.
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

/// Liste de résultats, et sa pagination.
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

/// Écran central d'information, partagé par l'état vide et l'état d'erreur.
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
