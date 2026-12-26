import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('crypto.subtle')
external _Subtle? get _subtle;

extension type _Subtle._(JSObject _) implements JSObject {
  external JSPromise<JSObject> importKey(
    JSString format,
    JSUint8Array keyData,
    JSString algorithm,
    JSBoolean extractable,
    JSArray<JSString> usages,
  );

  external JSPromise<JSArrayBuffer> deriveBits(
    JSObject algorithm,
    JSObject key,
    JSNumber length,
  );
}

/// PBKDF2-HMAC-SHA256 par WebCrypto : natif, rapide, et sans figer la page
/// (dans un navigateur, `compute` tourne sur le fil de l’interface).
///
/// Renvoie `null` hors contexte sécurisé (http autre que localhost), où
/// WebCrypto n’existe pas.
Future<String>? nativePbkdf2(String password, String salt, int iterations) {
  final subtle = _subtle;
  if (subtle == null) return null;
  return _derive(subtle, password, salt, iterations);
}

Future<String> _derive(
  _Subtle subtle,
  String password,
  String salt,
  int iterations,
) async {
  final key = await subtle
      .importKey(
        'raw'.toJS,
        Uint8List.fromList(utf8.encode(password)).toJS,
        'PBKDF2'.toJS,
        false.toJS,
        ['deriveBits'.toJS].toJS,
      )
      .toDart;
  final algorithm = JSObject()
    ..['name'] = 'PBKDF2'.toJS
    ..['hash'] = 'SHA-256'.toJS
    ..['salt'] = base64Decode(salt).toJS
    ..['iterations'] = iterations.toJS;
  final bits = await subtle.deriveBits(algorithm, key, 256.toJS).toDart;
  return base64Encode(bits.toDart.asUint8List());
}
