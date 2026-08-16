import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:travelog/data/rate_service.dart';

void main() {
  group('ExchangeRateService.fetchRate', () {
    test('inverts API rate: 1 CNY = 20 JPY -> 1 JPY = 0.05 CNY', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), 'https://open.er-api.com/v6/latest/CNY');
        return http.Response(
          '{"result":"success","rates":{"JPY":20.0,"USD":0.14}}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final service = ExchangeRateService(client: client);
      final rate = await service.fetchRate(from: 'JPY', to: 'CNY');
      expect(rate, closeTo(0.05, 1e-9));
    });

    test('throws on non-200', () async {
      final client = MockClient((request) async => http.Response('', 500));
      final service = ExchangeRateService(client: client);
      expect(
        () => service.fetchRate(from: 'JPY', to: 'CNY'),
        throwsA(isA<Exception>()),
      );
    });

    test('throws on missing currency', () async {
      final client = MockClient((request) async => http.Response(
            '{"result":"success","rates":{"USD":0.14}}',
            200,
          ));
      final service = ExchangeRateService(client: client);
      expect(
        () => service.fetchRate(from: 'JPY', to: 'CNY'),
        throwsA(isA<Exception>()),
      );
    });

    test('throws on result != success', () async {
      final client = MockClient((request) async => http.Response(
            '{"result":"error","error-type":"unknown-code"}',
            200,
          ));
      final service = ExchangeRateService(client: client);
      expect(
        () => service.fetchRate(from: 'JPY', to: 'CNY'),
        throwsA(isA<Exception>()),
      );
    });
  });
}
