/// Öffentliche Rechtsseiten, ausgeliefert über GitHub Pages aus `docs/`.
///
/// Die Play Console verlangt für Datenschutzerklärung und Kontolöschung
/// öffentlich erreichbare HTTPS-Adressen; dieselben Adressen verlinkt die App.
/// Wer die Seiten umzieht, muss sie hier und in der Play Console ändern.
abstract final class LegalUrls {
  static const String base = 'https://ivel10go.github.io/zitate-app';
  static const String privacyPolicy = '$base/privacy_policy.html';
  static const String accountDeletion = '$base/konto-loeschen.html';
  static const String impressum = '$base/impressum.html';
}
