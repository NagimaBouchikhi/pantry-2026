# Séance 5 · TP : gestion d'état avec BLoC

Deux exercices, un par créneau de TP. À l'issue de la séance, la recherche vit dans un bloc qui
filtre la frappe et règle les courses, et des favoris partagés entre écrans s'affichent sans
reconstruire ce qui n'a pas changé.

| | Exercice | Créneau |
|---|---|---|
| 1 | Recherche : un `Cubit`, puis un `Bloc` avec debounce et `restartable` | TP 1, 60 min |
| 2 | Favoris : un cubit partagé, la granularité des reconstructions, un observateur | TP 2, 60 min |

L'exercice 2 ne dépend pas de l'exercice 1. Si le temps manque, **l'exercice 1 est la priorité en
séance** : il porte les transformers, qui sont le sujet principal. L'exercice 2 peut se
terminer en dehors.

## Démarrer

```bash
git switch session-05-start
flutter pub get
dart run build_runner build
flutter run -d chrome
```

La génération de code est nécessaire dès le départ : l'état du stock est écrit avec `freezed`.
Le `pubspec.yaml` déclare désormais `flutter_bloc`, qu'utilise le code fourni.

À partir de la pause de la séance 6, le service du cours répond `401` à toute requête sans jeton
d'accès. Ce TP se rejoue alors sur les données de `assets/mocks/`, qui honorent aussi
`PANTRY_DELAY_MS` et `PANTRY_FAULT` :

```bash
flutter run -d chrome --dart-define=PANTRY_OFFLINE=true
```

Travailler sur une branche personnelle, au nom de la personne ou des membres du groupe
(`tp05-alice-bob` pour un TP fait à deux) :

```bash
git switch -c tp05-<noms>
```

Le travail est poussé en fin de séance sur un fork du dépôt du cours, **un seul par groupe**. Le
préparer dès le début du TP :

1. Sur `github.com/mduruisseau/pantry-2026`, bouton *Fork*, depuis le compte GitHub d'un membre
   du groupe.
2. Sur le poste qui poussera, déclarer ce fork comme remote `perso`, où `<login>` est le compte
   qui porte le fork :

```bash
git remote add perso https://github.com/<login>/pantry-2026.git
```

`origin` reste le dépôt du cours : les branches des séances suivantes y sont publiées.

## Point de départ

La branche part du corrigé de la séance 4. Trois changements, déjà faits :

- **le stock est un `StockCubit`**, qui remplace la portée écrite en séance 3. C'est l'exemple à
  lire avant de commencer : `lib/blocs/stock_cubit.dart` et `lib/blocs/stock_state.dart`, puis la
  façon dont `StockPage` s'en sert ;
- **`RepositoryProvider`** remplace la portée du repository écrite en séance 4. Le repository se
  lit par `context.read<ProductRepository>()` ;
- **`SearchState` a déménagé** dans `lib/blocs/`, sans changer d'une ligne. Il deviendra l'état du
  bloc de recherche.

Fourni, et hors sujet du TP :

| Fichier | Rôle |
|---|---|
| `lib/blocs/stock_cubit.dart`, `stock_state.dart` | le stock, modèle pour l'exercice 1 |
| `lib/core/debounce.dart` | la fonction `debounced`, qui retarde un flux jusqu'à une pause |
| `lib/data/fault_injection_interceptor.dart` | `PANTRY_DELAY_MS=random`, en plus des pannes de la séance 4 |

## Outils de vérification

**Rendre la course visible.** Un retard fixe retarde toutes les requêtes d'autant : elles reviennent
dans l'ordre où elles sont parties. `random` tire un retard différent pour chaque requête, entre 0
et 3 s :

```bash
flutter run -d chrome --dart-define=PANTRY_DELAY_MS=random
```

**Compter les requêtes.** `dio` fournit un intercepteur qui journalise chaque requête dans la
console. L'ajouter en tête de `createDio()`, le temps de vérifier :

```dart
dio.interceptors.insert(0, LogInterceptor(requestHeader: false, responseHeader: false));
```

Chaque requête imprime un bloc qui commence par `*** Request ***`. Compter ces blocs, et non les
lignes `uri:`, imprimées une fois à l'aller et une fois au retour.

**Voir les reconstructions.** Une ligne en tête de `main` fait imprimer chaque widget reconstruit,
le temps de vérifier :

```dart
debugPrintRebuildDirtyWidgets = true;
```

Chaque construction imprime `Building` suivi du widget, chaque reconstruction `Rebuilding`.
`package:flutter/material.dart` exporte la variable. Rebuild Stats, dans les DevTools, ne compte
pas les reconstructions d'une application web.

---

## Exercice 1 · recherche dans un `Cubit`, puis dans un `Bloc`

### Paquets à ajouter

```bash
flutter pub add bloc_concurrency:0.3.0
```

`bloc_concurrency` fournit les transformers `concurrent`, `sequential`, `droppable` et `restartable`.

### Travail attendu

1. **Un `SearchCubit`.** La logique de recherche quitte `SearchPage` pour un
   `Cubit<SearchState>` dans `lib/blocs/search_cubit.dart`. L'écran crée le cubit par
   `BlocProvider`, l'appelle par `context.read`, et affiche l'état par `BlocBuilder`. La recherche
   part encore à la validation, comme en séance 4.
2. **Un commit**, pour garder le point de comparaison : `git add -A && git commit -m "search cubit"`.
   `git commit -a` seul n'enregistre pas un fichier créé.
3. **Un `SearchBloc`**, à la place du cubit. Deux événements, aux noms imposés pour que le débrief
   compare les mêmes choses :

   | Événement | Émis quand |
   |---|---|
   | `SearchTermsChanged(String terms)` | la saisie change, **à chaque frappe**, et à la validation |
   | `SearchPageRequested(int page)` | une autre page de résultats est demandée |

   La recherche part désormais au fil de la frappe. Un transformer décide combien de recherches
   en sortent : attendre 300 ms sans frappe, puis ne garder que la dernière recherche.
4. **Comparer les deux versions** : `git add -A && git commit -m "search bloc"`, puis
   `git diff HEAD~1 HEAD`.

### Critères d'acceptation

- [ ] `SearchPage` n'a plus aucun champ d'état de recherche, ni aucun `setState` pour elle. Le
      `TextEditingController` y reste
- [ ] Le bloc est créé par `SearchPage`, et non à la racine de l'application
- [ ] Taper « nutella » d'une traite produit **un seul** bloc `*** Request ***` dans la console
- [ ] Avec `PANTRY_DELAY_MS=random`, taper « no », attendre une demi-seconde, puis compléter en
      « noisettes ». Répété dix fois, l'écran affiche à chaque fois les résultats de « noisettes »
- [ ] Quitter l'écran pendant une recherche ne produit aucune exception dans la console
- [ ] Les comportements de la séance 4 tiennent : `123` et `3770123456783` donnent un état vide,
      `PANTRY_FAULT=429` affiche le délai de cinq secondes
- [ ] `flutter analyze` ne signale rien

### Points d'attention

**Un transformer est une fonction.** `EventTransformer<E>` prend le flux des événements et une
fonction qui traite chacun, et renvoie un flux. Composer le debounce et `restartable` revient à
appeler l'un sur ce que produit l'autre.

**Le debounce seul ne règle pas la course.** Il réduit le nombre de recherches, mais deux
recherches espacées de plus de 300 ms peuvent encore revenir dans le désordre.

**`context.read` dans un callback, `context.watch` dans `build`.** Lire par `watch` dans un
`onChanged` tente d'inscrire une dépendance hors de tout `build`. Une assertion l'arrête à
l'exécution : « Tried to listen to a value exposed with provider, from outside of the widget
tree ». `provider` est le paquet sur lequel `flutter_bloc` repose.

**Un bloc créé par un écran se ferme avec lui** : `BlocProvider` appelle `close()`, et la requête
en cours n'a plus de destinataire.

---

## Exercice 2 · favoris partagés

### Travail attendu

1. **Un `FavoritesCubit`**, dont l'état est l'ensemble des codes-barres favoris, avec une méthode
   `toggle(String barcode)`. Il est fourni **à la racine**, dans `main.dart` : la liste et la fiche
   en ont besoin.
2. **Une étoile** sur chaque ligne de la liste et sur la fiche produit, dans un widget
   `FavoriteButton(barcode: …)`.
3. **Un compteur** de favoris dans la barre de `StockPage`, par exemple un `Badge`.
4. **Un `BlocObserver`** branché dans `main`, qui affiche dans la console les événements reçus
   (`onEvent`) et les changements d'état (`onChange`).

### Critères d'acceptation

- [ ] Marquer un favori change l'étoile et le compteur ; le marquer une seconde fois les rétablit
- [ ] L'étoile de la fiche et celle de la ligne restent cohérentes après un retour à la liste
- [ ] Avec `debugPrintRebuildDirtyWidgets = true;` en première ligne de `main`, marquer un favori
      n'affiche aucune ligne `Rebuilding ProductListTile` dans la console
- [ ] Les étoiles des autres lignes ne se reconstruisent pas non plus
- [ ] Si l'exercice 1 est fait, taper « nutella » dans la recherche affiche sept événements
      `SearchTermsChanged` dans la console, et beaucoup moins de changements d'état
- [ ] `flutter analyze` ne signale rien

### Points d'attention

**`BlocSelector` réduit l'état à ce dont un widget a besoin.** Le compteur ne dépend que du nombre
de favoris, une étoile que d'un booléen. Un `BlocBuilder<FavoritesCubit, …>` placé autour de la
page entière reconstruirait tout à chaque favori.

**L'observateur voit tout.** Branché une fois dans `main`, il trace tous les blocs et cubits de
l'application sans toucher à leur code. Un `Cubit` n'a pas d'événement : il ne passe que par
`onChange`.

**Un hot restart vide le stock**, comme le rechargement de la page : rien n'est persisté avant la
séance 7. Un hot reload le conserve, mais ne réexécute pas `main`. Poser
`debugPrintRebuildDirtyWidgets` et l'observateur dans `main` avant d'ajouter les deux ou trois
produits de la mesure.

**`runtimeType` ne vaut qu'en debug.** Un build de release raccourcit les noms de classe, et la
trace n'affiche plus que `minified:…`. Lire la console sous `flutter run`.

## Pour aller plus loin

**Retirer un produit du stock le retire des favoris**, sans que `StockCubit` et `FavoritesCubit`
se connaissent. Un `BlocListener` placé à la racine réagit au changement du stock, et ne construit
rien.

**Pagination continue.** Charger la page suivante à l'approche du bas de la liste, tant que
`ProductPage.hasMore` est vrai, en conservant les résultats déjà obtenus. Le transformer de
l'événement qui la demande est à choisir.

## Fin de séance

Committer le travail, puis le pousser sur le fork. Le commit sert aussi à la séance suivante :
`git switch` refuse de changer de branche, ou emporte les modifications en cours, tant qu'elles ne
sont pas committées.

```bash
git add -A
git commit -m "TP 5"
git push -u perso tp05-<noms>
```

Le travail poussé n'est pas noté.

Le corrigé est publié sur `session-05-solution` à l'issue de la séance.
