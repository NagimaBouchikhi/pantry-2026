/// Ce que l'écran de recherche demande au bloc.
///
/// Un événement décrit ce qui s'est passé, pas ce qu'il faut faire : « la
/// saisie a changé », et non « lance une recherche ». C'est le bloc qui décide
/// de ce qu'il en fait, et le transformer qui décide **quand**.
sealed class SearchEvent {
  const SearchEvent();
}

/// La saisie a changé, à la frappe ou à la validation.
final class SearchTermsChanged extends SearchEvent {
  const SearchTermsChanged(this.terms);

  final String terms;
}

/// Une autre page de résultats est demandée.
final class SearchPageRequested extends SearchEvent {
  const SearchPageRequested(this.page);

  final int page;
}
