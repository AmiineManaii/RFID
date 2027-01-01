import 'dart:convert';
import 'package:http/http.dart' as http;

/// Service de communication REST avec le backend FastAPI (RFID/backend/api_server.py)
/// Remplacez [baseUrl] par l'adresse IP locale de votre PC (ex: http://192.168.1.15:8000)
/// lorsque vous testez sur un vrai smartphone (Infinix).
class ApiService {
  // Pour emulateur Android : http://10.0.2.2:8000
  // Pour vrai telephone sur le meme Wi-Fi : http://IP_DE_VOTRE_PC:8000
  static String baseUrl = 'http://192.168.100.2:8000';

  static const Duration _timeout = Duration(seconds: 6);

  static Uri _uri(String path) => Uri.parse('$baseUrl$path');

  // --- ESP32 Status ---
  static Future<Map<String, dynamic>> getEsp32Status() async {
    final res = await http.get(_uri('/status')).timeout(_timeout);
    if (res.statusCode == 200) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Erreur status ESP32 (${res.statusCode})');
  }

  // --- Badges RFID ---
  static Future<List<Map<String, dynamic>>> getBadges() async {
    final res = await http.get(_uri('/badges')).timeout(_timeout);
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    }
    throw Exception('Erreur chargement badges (${res.statusCode})');
  }

  static Future<Map<String, dynamic>> createBadge({
    required String uid,
    required String nom,
    String prenom = '',
    int? age,
    String role = 'Membre',
    String departement = '',
    bool autorise = true,
  }) async {
    final res = await http
        .post(
          _uri('/badges'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'uid': uid,
            'nom': nom,
            'prenom': prenom,
            'age': age,
            'role': role,
            'departement': departement,
            'autorise': autorise,
          }),
        )
        .timeout(_timeout);
    if (res.statusCode == 200 || res.statusCode == 201) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Erreur ajout badge (${res.statusCode})');
  }

  static Future<Map<String, dynamic>> updateBadge({
    required String uid,
    String? nom,
    String? prenom,
    int? age,
    String? role,
    String? departement,
    bool? autorise,
  }) async {
    final body = <String, dynamic>{};
    if (nom != null) body['nom'] = nom;
    if (prenom != null) body['prenom'] = prenom;
    if (age != null) body['age'] = age;
    if (role != null) body['role'] = role;
    if (departement != null) body['departement'] = departement;
    if (autorise != null) body['autorise'] = autorise;

    final encodedUid = Uri.encodeComponent(uid);
    final res = await http
        .put(
          _uri('/badges/$encodedUid'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Erreur mise a jour badge (${res.statusCode})');
  }

  static Future<void> deleteBadge(String uid) async {
    final encodedUid = Uri.encodeComponent(uid);
    final res = await http.delete(_uri('/badges/$encodedUid')).timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('Erreur suppression badge (${res.statusCode})');
    }
  }

  // --- Historique ---
  static Future<List<Map<String, dynamic>>> getHistorique({int limit = 100}) async {
    final res =
        await http.get(_uri('/historique?limit=$limit')).timeout(_timeout);
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    }
    throw Exception('Erreur chargement historique (${res.statusCode})');
  }

  // --- Alertes ---
  static Future<List<Map<String, dynamic>>> getAlertes({int limit = 50}) async {
    final res = await http.get(_uri('/alertes?limit=$limit')).timeout(_timeout);
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    }
    throw Exception('Erreur chargement alertes (${res.statusCode})');
  }

  static Future<void> clearAlertes() async {
    final res = await http.delete(_uri('/alertes')).timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('Erreur suppression alertes (${res.statusCode})');
    }
  }

  // --- Parametres (MongoDB) ---
  static Future<Map<String, dynamic>> getSettings() async {
    final res = await http.get(_uri('/settings')).timeout(_timeout);
    if (res.statusCode == 200) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Erreur chargement parametres (${res.statusCode})');
  }

  static Future<Map<String, dynamic>> updateSettings({
    bool? pushNotifications,
    bool? darkMode,
    bool? alertRefusedAttempts,
    bool? buzzerActive,
    int? doorOpenDuration,
  }) async {
    final body = <String, dynamic>{};
    if (pushNotifications != null) body['push_notifications'] = pushNotifications;
    if (darkMode != null) body['dark_mode'] = darkMode;
    if (alertRefusedAttempts != null) {
      body['alert_refused_attempts'] = alertRefusedAttempts;
    }
    if (buzzerActive != null) body['buzzer_active'] = buzzerActive;
    if (doorOpenDuration != null) body['door_open_duration'] = doorOpenDuration;

    final res = await http
        .put(
          _uri('/settings'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    throw Exception('Erreur mise a jour parametres (${res.statusCode})');
  }

  // --- Commande Porte (MQTT via FastAPI) ---
  static Future<void> commanderPorte(String action, {String? uid}) async {
    final query = (uid != null && uid.isNotEmpty)
        ? '?uid=${Uri.encodeQueryComponent(uid)}'
        : '';
    final res = await http.post(_uri('/porte/$action$query')).timeout(_timeout);
    if (res.statusCode == 403) {
      throw Exception('Badge inconnu ou bloque : ouverture refusee');
    }
    if (res.statusCode != 200) {
      throw Exception('Erreur commande porte (${res.statusCode})');
    }
  }
}
