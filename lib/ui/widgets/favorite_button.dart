import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:pantry/blocs/favorites_cubit.dart';

// Étoile de favori partagée par la liste et la fiche
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({required this.barcode, super.key});

  final String barcode;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<FavoritesCubit, Set<String>, bool>(
      selector: (favorites) => favorites.contains(barcode),
      builder: (context, isFavorite) => IconButton(
        tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
        icon: Icon(isFavorite ? Icons.star : Icons.star_border),
        onPressed: () => context.read<FavoritesCubit>().toggle(barcode),
      ),
    );
  }
}
