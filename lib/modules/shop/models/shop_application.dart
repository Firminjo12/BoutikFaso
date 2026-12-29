import 'dart:typed_data';

/// Où en est la boutique du compte.
enum ShopStatus {
  /// Compte créé, boutique pas encore demandée.
  none,

  /// Dossier envoyé, en attente d’un administrateur.
  pending,

  /// Dossier refusé : il doit être corrigé puis renvoyé.
  rejected,

  /// Boutique ouverte : ventes, caisse, dettes et dépenses.
  validated;

  static ShopStatus? parse(String? value) =>
      ShopStatus.values.where((status) => status.name == value).firstOrNull;
}

/// Exemples proposés à l’étape 1 : le commerçant peut écrire autre chose.
const shopActivities = [
  'Boutique de quartier',
  'Alimentation générale',
  'Quincaillerie',
  'Habillement et chaussures',
  'Cosmétiques et beauté',
  'Téléphonie et accessoires',
  'Restaurant',
  'Boulangerie et pâtisserie',
  'Couture',
  'Salon de coiffure',
  'Pharmacie',
  'Librairie et papeterie',
  'Pièces détachées',
];

/// Dossier de création de boutique : informations de l’étape 1, CNIB de
/// l’étape 2. Les photos de la CNIB quittent l’appareil à l’envoi.
class ShopApplication {
  const ShopApplication({
    this.name = '',
    this.activity = '',
    this.phone = '',
    this.city = '',
    this.district = '',
    this.landmark = '',
    this.storefront,
    this.cnibNumber = '',
    this.cnibName = '',
    this.recto,
    this.verso,
  });

  factory ShopApplication.fromJson(Map<String, dynamic> json) =>
      ShopApplication(
        name: json['name']?.toString() ?? '',
        activity: json['activity']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        city: json['city']?.toString() ?? '',
        district: json['district']?.toString() ?? '',
        landmark: json['landmark']?.toString() ?? '',
        cnibNumber: json['cnib_number']?.toString() ?? '',
        cnibName: json['cnib_name']?.toString() ?? '',
      );

  final String name;
  final String activity;
  final String phone;
  final String city;
  final String district;
  final String landmark;
  final Uint8List? storefront;
  final String cnibNumber;
  final String cnibName;
  final Uint8List? recto;
  final Uint8List? verso;

  /// Par exemple « Gounghin, Ouagadougou ».
  String get address =>
      [district, city].where((part) => part.isNotEmpty).join(', ');

  bool get identityComplete =>
      cnibNumber.isNotEmpty &&
      cnibName.isNotEmpty &&
      recto != null &&
      verso != null;

  Map<String, String> toJson() => {
    'name': name,
    'activity': activity,
    'phone': phone,
    'city': city,
    'district': district,
    'landmark': landmark,
    'cnib_number': cnibNumber,
    'cnib_name': cnibName,
  };

  ShopApplication copyWith({
    String? name,
    String? activity,
    String? phone,
    String? city,
    String? district,
    String? landmark,
    Uint8List? Function()? storefront,
    String? cnibNumber,
    String? cnibName,
    Uint8List? Function()? recto,
    Uint8List? Function()? verso,
  }) => ShopApplication(
    name: name ?? this.name,
    activity: activity ?? this.activity,
    phone: phone ?? this.phone,
    city: city ?? this.city,
    district: district ?? this.district,
    landmark: landmark ?? this.landmark,
    storefront: storefront == null ? this.storefront : storefront(),
    cnibNumber: cnibNumber ?? this.cnibNumber,
    cnibName: cnibName ?? this.cnibName,
    recto: recto == null ? this.recto : recto(),
    verso: verso == null ? this.verso : verso(),
  );
}

/// Contrôles de l’étape 1 et de l’étape 2.
abstract final class ShopRules {
  /// Longueur acceptée par le serveur.
  static const activityMaxLength = 80;

  static String _plain(String value) {
    const accents = 'àâäéèêëîïôöùûüç';
    const letters = 'aaaeeeeiioouuuc';
    final text = value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return text.split('').map((letter) {
      final index = accents.indexOf(letter);
      return index < 0 ? letter : letters[index];
    }).join();
  }

  /// Exemples contenant le texte saisi, sans tenir compte des accents.
  static Iterable<String> activitySuggestions(String value) {
    final query = _plain(value);
    return shopActivities.where(
      (item) => _plain(item).contains(query) && item != value,
    );
  }

  /// « restaurant » devient « Restaurant » ; un autre texte est gardé.
  static String cleanActivity(String value) => shopActivities.firstWhere(
    (item) => _plain(item) == _plain(value),
    orElse: () => value.trim().replaceAll(RegExp(r'\s+'), ' '),
  );

  /// Les 8 chiffres d’un numéro burkinabè, sans l’indicatif +226.
  static String localDigits(String phone) {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00226')) digits = digits.substring(5);
    if (digits.startsWith('226') && digits.length > 8) {
      digits = digits.substring(3);
    }
    return digits;
  }

  static String? name(String value) =>
      value.trim().length < 2 ? 'Saisissez le nom de votre boutique.' : null;

  static String? phone(String value) {
    final digits = localDigits(value);
    if (digits.isEmpty) return 'Saisissez le téléphone de la boutique.';
    if (digits.length != 8) return 'Numéro incomplet : 8 chiffres attendus.';
    return null;
  }

  static String? required(String value, String message) =>
      value.trim().isEmpty ? message : null;

  /// Par exemple « +226 70 12 34 56 ».
  static String formatPhone(String value) {
    final digits = localDigits(value);
    if (digits.length != 8) return value.trim();
    return '+226 ${digits.substring(0, 2)} ${digits.substring(2, 4)} '
        '${digits.substring(4, 6)} ${digits.substring(6)}';
  }

  static String? cnibNumber(String value) {
    final clean = value.replaceAll(RegExp(r'\s'), '');
    if (clean.isEmpty) return 'Saisissez le numéro inscrit sur la carte.';
    if (!RegExp(r'^[A-Za-z0-9]{6,12}$').hasMatch(clean)) {
      return 'Numéro invalide : lettres et chiffres, sans espace.';
    }
    return null;
  }
}
