import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smartparking/services/api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const successBody =
      '{"success":true,"data":['
      '{"slot":1,"status":"Tersedia","distance":150,"updatedAt":"2026-12-01T00:00:00.000Z"},'
      '{"slot":2,"status":"Terisi","distance":8,"updatedAt":"2026-12-01T00:00:00.000Z"},'
      '{"slot":3,"status":"Tersedia","distance":150,"updatedAt":"2026-12-01T00:00:00.000Z"},'
      '{"slot":4,"status":"Tersedia","distance":150,"updatedAt":"2026-12-01T00:00:00.000Z"}'
      ']}';

  setUp(() {
    ApiService.resetActiveUrl();
  });

  test('falls back to default URL when saved URL unreachable', () async {
    SharedPreferences.setMockInitialValues({
      'api_base_url': 'http://10.0.0.9:5001/api/parking',
    });
    final client = MockClient((request) async {
      if (request.url.host == '192.168.4.1') {
        return http.Response(successBody, 200);
      }
      throw http.ClientException('unreachable');
    });

    final slots = await ApiService.fetchParkingStatus(client: client);

    expect(slots, hasLength(4));
  });

  test('uses saved URL first when it responds', () async {
    SharedPreferences.setMockInitialValues({
      'api_base_url': 'http://localhost:5001/api/parking',
    });
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(successBody, 200);
    });

    final slots = await ApiService.fetchParkingStatus(client: client);

    expect(slots, hasLength(4));
    expect(requests, hasLength(1));
    expect(requests.single.host, 'localhost');
  });

  test('throws when all candidates fail', () async {
    SharedPreferences.setMockInitialValues({
      'api_base_url': 'http://10.0.0.9:5001/api/parking',
    });
    final client = MockClient((request) async {
      throw http.ClientException('unreachable');
    });

    await expectLater(
      ApiService.fetchParkingStatus(client: client),
      throwsA(isA<Exception>()),
    );
  });

  test('parses response without updatedAt', () async {
    SharedPreferences.setMockInitialValues({
      'api_base_url': 'http://192.168.4.1/api/parking',
    });
    const esp32Body =
        '{"success":true,"data":['
        '{"slot":1,"status":"Tersedia","distance":150},'
        '{"slot":2,"status":"Terisi","distance":8},'
        '{"slot":3,"status":"Tersedia","distance":150},'
        '{"slot":4,"status":"Tersedia","distance":150}'
        ']}';
    final client = MockClient((request) async {
      return http.Response(esp32Body, 200);
    });

    final before = DateTime.now();
    final slots = await ApiService.fetchParkingStatus(client: client);
    final after = DateTime.now();

    expect(slots, hasLength(4));
    for (final slot in slots) {
      expect(
        slot.updatedAt.isAfter(before.subtract(const Duration(seconds: 1))),
        isTrue,
      );
      expect(
        slot.updatedAt.isBefore(after.add(const Duration(seconds: 1))),
        isTrue,
      );
    }
  });
}
