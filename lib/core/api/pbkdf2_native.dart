/// Hors navigateur, le calcul passe par un isolat : rien à accélérer ici.
Future<String>? nativePbkdf2(String password, String salt, int iterations) =>
    null;
