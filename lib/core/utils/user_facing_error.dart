import 'dart:async';

import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns an exception into one plain German sentence a reader can act on.
///
/// Screens used to print `'Fehler: $error'`, which put stack-trace fragments
/// such as `SocketException: Failed host lookup` or `PostgrestException(...)`
/// in front of users. Raw details still go to `debugPrint`/crash reporting;
/// this is only for what is shown on screen.
String userFacingErrorMessage(Object? error) {
  if (error == null) {
    return 'Etwas ist schiefgelaufen. Bitte versuche es noch einmal.';
  }

  if (error is TimeoutException) {
    return 'Das hat zu lange gedauert. Prüfe deine Verbindung und versuche es '
        'noch einmal.';
  }

  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login') ||
        message.contains('invalid credentials')) {
      return 'E-Mail-Adresse oder Passwort stimmen nicht.';
    }
    if (message.contains('already registered') ||
        message.contains('already exists')) {
      return 'Für diese E-Mail-Adresse gibt es schon ein Konto. Melde dich an.';
    }
    if (message.contains('email not confirmed')) {
      return 'Bitte bestätige zuerst deine E-Mail-Adresse über den Link, den '
          'wir dir geschickt haben.';
    }
    if (message.contains('password')) {
      return 'Das Passwort ist zu kurz oder zu einfach. Nimm mindestens 8 '
          'Zeichen.';
    }
    return 'Die Anmeldung hat nicht geklappt. Bitte versuche es noch einmal.';
  }

  if (error is PlatformException) {
    final code = error.code.toLowerCase();
    if (code.contains('cancel')) {
      return 'Abgebrochen.';
    }
    if (code.contains('network')) {
      return _offline;
    }
  }

  final text = error.toString().toLowerCase();
  if (text.contains('socketexception') ||
      text.contains('failed host lookup') ||
      text.contains('clientexception') ||
      text.contains('network is unreachable') ||
      text.contains('connection refused') ||
      text.contains('connection closed')) {
    return _offline;
  }

  if (error is PostgrestException) {
    return 'Der Server hat die Anfrage abgelehnt. Bitte versuche es später '
        'noch einmal.';
  }

  return 'Etwas ist schiefgelaufen. Bitte versuche es noch einmal.';
}

const _offline =
    'Keine Internetverbindung. Prüfe WLAN oder mobile Daten und versuche es '
    'noch einmal.';
