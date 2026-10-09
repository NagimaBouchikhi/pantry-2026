# Séance 4 · corrigé

Ce document commente les décisions. L'énoncé est dans `TP.md` de `session-04-start`.

## Client HTTP

`lib/core/api_client.dart` contient l'URL de base, le drapeau de repli hors ligne, et la fabrique
du `Dio`.

Les deux valeurs viennent de `String.fromEnvironment` et `bool.fromEnvironment`, donc de la ligne de
commande. Aucun widget ne cite d'URL. Le service du cours est la valeur par défaut, et passer au jeu
de mocks est une option de lancement :

```bash
flutter run -d chrome --dart-define=PANTRY_OFFLINE=true
```

C'est la première apparition concrète de `--dart-define`, que la séance 10 distingue de `--flavor`.

**Les deux délais sont explicites.** Sans délai, `PANTRY_FAULT=timeout` laisse l'écran en
chargement indéfiniment : le service garde la connexion ouverte sans répondre. Avec cinq secondes,
l'erreur arrive au bout de cinq secondes. Dans Chrome, l'exception levée est un
`connectionTimeout`, aucun en-tête n'étant arrivé : `ApiFailure.from` range donc tous les types de
délai dans `RequestTimeout`.

**`validateStatus` accepte tout ce qui est inférieur à 500.** Les `4xx` arrivent comme des réponses
et non comme des exceptions, ce qui permet de traiter le `404` d'un produit absent comme un cas
nominal. Avec le réglage par défaut, ce `404` devient une `DioException`, et l'écran affiche « Le
service a répondu par une erreur (404) » pour un produit qui n'existe simplement pas.

**L'ordre des intercepteurs compte**, et il est fourni dès la branche de départ.
`FaultInjectionInterceptor` pose `_fault` et `_delay_ms` sur la requête ; `OfflineMocksInterceptor`
les lit. Enregistré dans l'autre ordre, le second ne trouve rien, et `PANTRY_FAULT` reste sans
effet.

## Objet de transport et domaine

Deux classes plutôt qu'une. `ProductDto` porte les noms, les types et les manques du service ;
`Product` porte ce dont l'application a besoin. `toDomain()` fait la conversion.

Le codegen écrit la lecture des clés et la vérification des types. Il ne décide pas qu'une chaîne
vide vaut une absence, ni qu'un Nutri-Score hors échelle n'est pas une note : ces règles restent
écrites à la main dans `toDomain`.

Quatre règles, toutes tirées de ce que la base contient :

| Règle | Produit qui l'impose |
|---|---|
| Le nom français prime, et une chaîne vide vaut une absence | `5449000054227`, nom français vide |
| Le repli se fait sur le nom par défaut | `6111242100985`, nom par défaut vide |
| La marque suit la même règle | `6111180000231`, marque vide |
| Le Nutri-Score n'est retenu que dans l'échelle `a` à `e` | `6111180000231`, noté `not-applicable` |

**Les conversions passent par des fonctions tolérantes** (`textOrNull`, `numberOrNull`,
`textListOrNull`) plutôt que par les transtypages que `json_serializable` génère par défaut.

Le transtypage généré `json['brands'] as String?` respecte le type déclaré et renvoie `""` pour la
levure : la fiche affiche alors une marque vide au lieu de n'en afficher aucune. Un transtypage
échoue par ailleurs dès que le type réel diffère du type supposé : `product_quantity` est un
nombre, et `as String?` sur ce champ lève un `TypeError`.

Le codegen vérifie le type déclaré, pas le sens de la valeur.

## Parsing manuel de l'exercice 1

L'exercice 1 lit la fiche à la main. Le `fromJson` ci-dessous construit le même objet de transport
que le code généré, avec les transtypages que `json_serializable` écrirait par défaut :

```dart
factory ProductDto.fromJson(Map<String, dynamic> json) {
  return ProductDto(
    code: json['code'] as String? ?? '',
    productName: json['product_name'] as String?,
    productNameFr: json['product_name_fr'] as String?,
    brands: json['brands'] as String?,
    quantity: json['quantity'] as String?,
    nutriScoreGrade: json['nutriscore_grade'] as String?,
    imageFrontSmallUrl: json['image_front_small_url'] as String?,
    imageFrontUrl: json['image_front_url'] as String?,
  );
}
```

Les quatre règles du tableau précédent restent dans `toDomain()`, inchangée : la chaîne vide et
`not-applicable` y sont écartées, pas dans `fromJson`. `product_quantity` n'est pas lu, l'écran
n'en a pas l'usage.

Le repository de l'exercice 1 est celui du corrigé, sans `ApiFailure` : une `DioException` remonte
telle quelle jusqu'au `FutureBuilder`, qui l'affiche par `snapshot.error`.

## Trois réponses du service

Ce sont celles de l'API publique, et le service comme l'intercepteur hors ligne les reproduisent :

```
3017620422003   200   status 1   le produit existe
3770123456783   404   status 0   code accepté, produit absent
123             200   status 0   code refusé, renvoyé sous la forme 00000123
```

La troisième ligne est le piège. Un client qui conclut du `200` que la requête a réussi affiche une
fiche vide, sans qu'aucune exception ne soit levée.

`fetchByBarcode` renvoie donc `Product?`, et traite les trois cas comme une absence. Le `404` est
distingué **avant** les autres statuts d'erreur : un `401` ou un `429` ne signifient pas que le
produit n'existe pas. Tester `status != 1` avant le statut HTTP affiche « aucun résultat » sur un
`401` : une session expirée passe pour un produit absent.

**L'écran envoie à la lecture produit toute saisie faite uniquement de chiffres**, sans vérifier sa
longueur. Filtrer sur 8 ou 13 chiffres envoie `123` en recherche plein texte : le `200` avec
`status: 0` devient inatteignable depuis l'écran, même si un appel direct à
`fetchByBarcode('123')` le traite. Juger un code valide revient au service.

## Erreurs nommées

`ApiFailure` est `sealed`, donc le `switch` qui la traduit en message est exhaustif : ajouter un cas
fait échouer la compilation là où il faudra le traiter.

Le produit absent n'y figure pas : une absence est une réponse, pas une panne.

La traduction en français vit dans l'écran, pas dans le repository. La séance 10 traduira
l'application sans toucher à `data/`, puisque aucune phrase n'y est écrite.

`Retry-After` n'est lisible depuis un navigateur que parce que le service le déclare dans
`Access-Control-Expose-Headers`. Sans cela, l'en-tête existe mais le navigateur le masque.

Un corps vide arrive comme `null` : le transformer par défaut de `dio` ne produit pas de `Map` pour
une réponse vide. Un JSON tronqué arrive comme une `DioException` dont l'erreur d'origine est une
`FormatException`. Les deux deviennent `MalformedResponse`.

## Quatre états

`SearchState` est `sealed`, avec quatre cas. Un booléen `isLoading` et une liste nullable
laisseraient exister des combinaisons qui n'ont pas de sens : chargement avec des résultats, erreur
et données simultanées.

`SearchEmpty` porte les termes recherchés, ce qui lui permet de couvrir deux situations avec un
seul type : la recherche n'a pas encore été lancée, ou elle n'a rien trouvé. Les deux appellent le
même écran et deux phrases différentes.

## Annulation

Rien n'annule un `Future`. Une recherche remplacée continue, et sa réponse peut arriver après celle
qui l'a remplacée.

Deux protections, et les deux sont nécessaires :

```dart
_inFlight?.cancel('nouvelle recherche');   // la requête s'arrête
if (!mounted || cancelToken != _inFlight) return;   // la réponse tardive est ignorée
```

Le jeton est également annulé dans `dispose` : une requête dont l'écran a disparu n'a plus de
destinataire.

L'annulation remonte sous la forme d'une `DioException` de type `cancel`. Elle est délibérée, donc
elle ne produit pas d'état d'erreur : le repository la laisse passer, l'écran l'ignore.

L'annulation précède tout retour anticipé, y compris celui de la saisie vide. Placée après, elle
laisse la réponse d'une recherche en cours revenir sous un champ vidé entre-temps. `_inFlight`
est aussi remis à `null` : une réponse déjà arrivée, que l'annulation ne peut plus arrêter, échoue
alors à la comparaison.

## Écriture dans la portée

**Changement par rapport à la séance 3**, fourni dans `session-04-start`.

En séance 3, le formulaire renvoyait le produit par `pop`, et la liste l'ajoutait. Cette forme
suppose qu'un appelant attende ce retour, alors que `go_router` reconstruit la pile de navigation
selon le chemin emprunté : en arrivant sur `/search` par une URL, puis en poussant `/add`, l'écran de
recherche est démonté. Son `mounted` est faux au retour, et le produit est perdu **sans message ni
erreur**.

Le défaut ne se voit qu'en pilotant l'application : le compilateur ne dit rien, et un appel direct
à la méthode réussit.

Le formulaire écrit donc lui-même dans `StockScope`, puis rejoint le stock par `go('/')`. Plus
aucun écran n'attend de valeur de navigation : la portée écrite en séance 3 rend ce passage inutile.

## Photos

Le service ne sert aucune image : il recompose les URL d'Open Food Facts, et le navigateur va les
chercher chez eux. `ProductImage` gère les trois cas, absence d'URL, chargement, échec, et retombe
sur la vignette de remplacement de la séance 2.

Le framework garde les images décodées en mémoire (`ImageCache`, 1000 images ou 100 Mo par
défaut) : une photo déjà affichée ne repasse pas par le réseau tant que l'application tourne. Sur le
web, la requête passe aussi par le cache HTTP du navigateur. Le cache disque sur mobile arrive avec
`cached_network_image`, en séance 8.

## Points à relever au débrief

1. **Que fait l'écran de `123` ?** Le service répond `200` avec `status: 0`. Une version qui ne lit
   que le statut HTTP affiche une fiche vide.
2. **Un `401` affiche-t-il « aucun résultat » ?** Une version qui teste `status != 1` avant le
   statut HTTP annonce un produit absent à une session expirée, ce que `PANTRY_FAULT=401` montre.
3. **Que devient `not-applicable` ?** Un `String?` la laisse passer jusqu'à l'affichage : seule une
   règle de domaine l'écarte.
4. **Chaîne vide et clé absente reçoivent-elles le même traitement ?** Trois produits du jeu de
   données l'imposent : `5449000054227`, `6111242100985` et `6111180000231`.
5. **De deux recherches lancées coup sur coup, laquelle s'affiche ?** Sans annulation ni
   comparaison, la réponse la plus lente l'emporte, même quand elle répond à la première.
6. **Une saisie vidée pendant une requête reste-t-elle vide ?** Seulement si l'annulation précède
   le retour anticipé sur la saisie vide.
7. **Un deuxième écran peut-il réutiliser le résultat d'une recherche ?** Non : il vit dans le
   `State` de `SearchPage`, que personne d'autre ne voit. La séance 5 le sort de l'écran.
