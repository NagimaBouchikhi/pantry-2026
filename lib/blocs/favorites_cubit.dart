import 'package:flutter_bloc/flutter_bloc.dart';

/// L'état est l'ensemble des codes-barres favoris.
class FavoritesCubit extends Cubit<Set<String>> {
  FavoritesCubit() : super(const {});

  void toggle(String barcode) {
    final next = {...state}; // copie : on ne modifie jamais l'état en place
    if (!next.remove(barcode)) next.add(barcode);
    emit(next);
  }
}