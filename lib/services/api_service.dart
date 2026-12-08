import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _defaultUrl = 'http://192.168.4.1/api/parking';
  static const String _prefKey = 'api_base_url';
  static String? _activeUrl;

  // URL yang terbukti hidup; dipakai duluan pada polling berikutnya.
  static void resetActiveUrl() {
    _activeUrl = null;
  }

  static Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefKey) ?? _defaultUrl;
  }

  static Future<bool> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(_prefKey, url);
  }

  static List<String> _candidates(String saved) {
    final urls = <String>[?_activeUrl, saved, _defaultUrl];
    return urls.toSet().toList();
  }

  static Future<List<ParkingSlot>> fetchParkingStatus({
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    try {
      final baseUrl = await getBaseUrl();
      Object? lastError;
      for (final url in _candidates(baseUrl)) {
        try {
          final response = await httpClient
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 2));
          if (response.statusCode == 200) {
            final Map<String, dynamic> jsonResponse = jsonDecode(response.body);
            if (jsonResponse['success'] == true) {
              final List<dynamic> data = jsonResponse['data'];
              _activeUrl = url;
              return data.map((json) => ParkingSlot.fromJson(json)).toList();
            }
          }
          lastError = 'HTTP ${response.statusCode} dari $url';
        } catch (e) {
          lastError = e;
        }
      }
      throw Exception('Gagal terhubung ke server: $lastError');
    } finally {
      if (client == null) httpClient.close();
    }
  }
}

class ParkingSlot {
  final int slot;
  final String status;
  final int distance;
  final DateTime updatedAt;

  ParkingSlot({
    required this.slot,
    required this.status,
    required this.distance,
    required this.updatedAt,
  });

  factory ParkingSlot.fromJson(Map<String, dynamic> json) {
    return ParkingSlot(
      slot: json['slot'],
      status: json['status'],
      distance: json['distance'],
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : DateTime.now(),
    );
  }

  bool get isOccupied => status.toLowerCase() == 'terisi';
}
