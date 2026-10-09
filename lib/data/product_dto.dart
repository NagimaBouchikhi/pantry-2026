import 'package:freezed_annotation/freezed_annotation.dart';

import 'package:pantry/models/product.dart';

part 'product_dto.freezed.dart';
part 'product_dto.g.dart';

/// Fiche produit telle que le service la renvoie.
///
/// Objet de transport, distinct du modèle de domaine : il reprend les noms,
/// les types et les manques du service, et rien d'autre. `Product` ne garde que
/// ce que les écrans affichent. [toDomain] passe de l'un à l'autre.
///
/// Le codegen écrit la lecture des clés et la vérification des types. Il ne
/// décide pas qu'une chaîne vide vaut une absence, ni que `not-applicable`
/// n'est pas un Nutri-Score : ces deux règles sont écrites à la main dans
/// [toDomain].
///
/// La classe est `abstract`, ce que `freezed` exige depuis sa version 3. Le
/// mot `final` n'est plus accepté dans un paramètre de constructeur depuis
/// Dart 3.13, que `freezed 4` suit.
@freezed
abstract class ProductDto with _$ProductDto {
  const factory ProductDto({
    @JsonKey(name: 'code', fromJson: textOrEmpty) required String code,
    // Chaque champ passe par une conversion tolérante. Le transtypage que le
    // codegen écrit par défaut, `json['product_name'] as String?`, respecte le
    // type déclaré mais rend la chaîne vide telle quelle, et échouerait sur une
    // valeur d'un autre type. Les deux cas existent dans une base alimentée par
    // des contributeurs, et le premier est dans le jeu de données du cours.
    @JsonKey(name: 'product_name', fromJson: textOrNull) String? productName,
    @JsonKey(name: 'product_name_fr', fromJson: textOrNull)
    String? productNameFr,
    @JsonKey(name: 'brands', fromJson: textOrNull) String? brands,
    @JsonKey(name: 'quantity', fromJson: textOrNull) String? quantity,
    // Tantôt un nombre, tantôt une chaîne, souvent absent.
    @JsonKey(name: 'product_quantity', fromJson: numberOrNull)
    double? productQuantity,
    @JsonKey(name: 'nutriscore_grade', fromJson: textOrNull)
    String? nutriScoreGrade,
    @JsonKey(name: 'image_front_small_url', fromJson: textOrNull)
    String? imageFrontSmallUrl,
    @JsonKey(name: 'image_front_url', fromJson: textOrNull)
    String? imageFrontUrl,
    @JsonKey(name: 'categories_tags_fr', fromJson: textListOrNull)
    List<String>? categoriesTagsFr,
  }) = _ProductDto;

  const ProductDto._();

  factory ProductDto.fromJson(Map<String, dynamic> json) =>
      _$ProductDtoFromJson(json);

  /// Projette la fiche de transport sur le modèle de domaine.
  ///
  /// Quatre règles, toutes tirées de ce que la base contient réellement :
  ///
  ///  - le nom français est préféré au nom par défaut, et une **chaîne vide
  ///    vaut une absence**. Le Coca-Cola porte un `product_name_fr` vide, le
  ///    produit `6111242100985` un `product_name` vide ;
  ///  - la marque suit la même règle : la levure `6111180000231` porte une
  ///    marque vide ;
  ///  - la contenance suit la même règle, et reste du texte libre : le
  ///    Nutella porte « 400 g e » ;
  ///  - le Nutri-Score n'est retenu que s'il appartient à l'échelle. La levure
  ///    porte `not-applicable`, qui est du bon type et n'est pas une note.
  Product toDomain({DateTime? expiresOn}) {
    return Product(
      barcode: code,
      name: _firstNonEmpty([productNameFr, productName]),
      brand: _firstNonEmpty([brands]),
      quantity: _firstNonEmpty([quantity]),
      nutriScore: _nutriScore(nutriScoreGrade),
      imageUrl: _firstNonEmpty([imageFrontSmallUrl]),
      largeImageUrl: _firstNonEmpty([imageFrontUrl, imageFrontSmallUrl]),
      categories: categoriesTagsFr ?? const [],
      expiresOn: expiresOn,
    );
  }

  static String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      final text = value?.trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return null;
  }

  /// Lettre de l'échelle Nutri-Score, ou `null`.
  ///
  /// La base contient aussi `unknown` et `not-applicable`, qui sont des états
  /// de l'évaluation et non des notes. Les laisser passer afficherait une
  /// lettre inexistante dans l'échelle.
  static String? _nutriScore(String? value) {
    final grade = value?.trim().toLowerCase() ?? '';
    return RegExp(r'^[a-e]$').hasMatch(grade) ? grade : null;
  }
}

/// Lit un nombre qui peut arriver en `num`, en `String`, ou pas du tout.
///
/// Déclarée au niveau du fichier parce que `json_serializable` référence la
/// fonction par son nom dans le code généré.
double? numberOrNull(Object? value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.replaceAll(',', '.'));
  }
  return null;
}

/// Lit un texte, quel que soit le type reçu.
String? textOrNull(Object? value) {
  if (value == null) {
    return null;
  }
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

/// Lit un texte obligatoire, en acceptant son absence plutôt qu'en échouant.
///
/// Le code-barres est la clé de la fiche, et le service le renvoie toujours.
/// Lever une exception sur l'unique fiche qui en manquerait ferait échouer
/// toute la page de résultats, là où un enregistrement vide se filtre.
String textOrEmpty(Object? value) => textOrNull(value) ?? '';

/// Lit une liste de textes, en ignorant les éléments qui n'en sont pas.
List<String>? textListOrNull(Object? value) {
  if (value is! List) {
    return null;
  }
  return [
    for (final item in value) ?textOrNull(item),
  ];
}
