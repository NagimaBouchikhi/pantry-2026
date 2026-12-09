// Les events que l'écran envoie au bloc
// un event dit ce qui s'est passe

sealed class SearchEvent {
  const SearchEvent();
}

final class SearchTermsChanged extends SearchEvent {
  const SearchTermsChanged(this.terms);

  final String terms;
}

final class SearchPageRequested extends SearchEvent {
  const SearchPageRequested(this.page);

  final int page;
}
