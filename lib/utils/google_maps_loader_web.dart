import 'dart:js_interop';

@JS('jalurKitaIsGoogleMapsReady')
external JSBoolean? _jsIsReady();

@JS('jalurKitaGetDefaultGoogleApiKey')
external JSString? _jsGetDefaultKey();

@JS('jalurKitaLoadGoogleMaps')
external JSPromise<JSBoolean>? _jsLoadMaps(JSString apiKey);

/// Mengecek apakah Google Maps JavaScript API sudah siap di DOM browser.
bool isGoogleMapsSdkReady() {
  try {
    return _jsIsReady()?.toDart ?? false;
  } catch (_) {
    return false;
  }
}

/// Membaca API key default bila diisi pada `web/index.html`.
String getBundledGoogleApiKey() {
  try {
    return (_jsGetDefaultKey()?.toDart ?? '').trim();
  } catch (_) {
    return '';
  }
}

/// Memuat Google Maps JavaScript API secara dinamis menggunakan [apiKey].
Future<bool> loadGoogleMapsSdk(String apiKey) async {
  try {
    final promise = _jsLoadMaps(apiKey.toJS);
    if (promise == null) return false;
    final res = await promise.toDart;
    return res.toDart;
  } catch (_) {
    return false;
  }
}
