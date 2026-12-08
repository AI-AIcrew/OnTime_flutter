import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationResult {
  final double latitude;
  final double longitude;

  const LocationResult({required this.latitude, required this.longitude});
}

class LocationService {
  LocationService._();

  static Future<LocationResult?> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('휴대폰 위치 서비스를 켜주세요.');
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('위치 권한이 허용되지 않았습니다.');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('설정에서 OnTime 위치 권한을 허용해주세요.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    return LocationResult(
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }

  static Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse(
      'http://192.168.219.100:5001/ontime-93484/us-central1/reverseGeocode',
    );

    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
    );

    if (response.statusCode != 200) {
      throw Exception('주소 변환 실패 (${response.statusCode}): ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (data['success'] != true) {
      throw Exception(data['message'] ?? '주소를 찾을 수 없습니다.');
    }

    final address = data['address'] as String?;

    if (address == null || address.isEmpty) {
      throw Exception('변환된 주소가 비어 있습니다.');
    }

    return address;
  }

  static Future<LocationResult?> getCoordinates(String address) async {
    return null;
  }
}
