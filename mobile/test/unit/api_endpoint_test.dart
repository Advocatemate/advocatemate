import 'dart:async';

import 'package:advocatemate/config/api_endpoint.dart';
import 'package:advocatemate/config/env.dart';
import 'package:advocatemate/core/providers.dart';
import 'package:advocatemate/storage/token_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSource implements ApiEndpointSource {
  _FakeSource([this.value]);
  String? value;
  final controller = StreamController<String?>.broadcast();

  @override
  Future<String?> current() async => value;

  @override
  Stream<String?> get updates => controller.stream;
}

ProviderContainer _container(_FakeSource source, {String initial = 'https://old.example.com'}) {
  final c = ProviderContainer(
    overrides: [
      tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
      apiBaseUrlProvider.overrideWith(() => ApiBaseUrl(initial: initial, source: source, allowHttp: false)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('normaliseApiOrigin', () {
    test('accepts an https origin and drops a trailing slash', () {
      expect(
        normaliseApiOrigin('https://a-b-c.trycloudflare.com', allowHttp: false),
        'https://a-b-c.trycloudflare.com',
      );
      expect(normaliseApiOrigin('  https://api.example.in/  ', allowHttp: false), 'https://api.example.in');
      expect(normaliseApiOrigin('https://api.example.in:8443', allowHttp: false), 'https://api.example.in:8443');
    });

    test('rejects empty, non-https, paths, queries and credentials', () {
      for (final bad in [
        null,
        '',
        '   ',
        'not a url',
        'api.example.in',
        'http://api.example.in',
        'ftp://api.example.in',
        'https://api.example.in/api/v1',
        'https://api.example.in?x=1',
        'https://api.example.in#top',
        'https://user:pass@api.example.in',
        'https://',
      ]) {
        expect(normaliseApiOrigin(bad, allowHttp: false), isNull, reason: '$bad');
      }
    });

    test('http only when allowed (development builds)', () {
      expect(normaliseApiOrigin('http://127.0.0.1:8000', allowHttp: true), 'http://127.0.0.1:8000');
      expect(normaliseApiOrigin('http://127.0.0.1:8000', allowHttp: false), isNull);
    });
  });

  group('resolveApiBaseUrl', () {
    test('uses a valid Remote Config address', () async {
      expect(
        await resolveApiBaseUrl(_FakeSource('https://new.example.com/'), allowHttp: false),
        'https://new.example.com',
      );
    });

    test('falls back to the built-in address when there is no source or the value is unusable', () async {
      final builtIn = normaliseApiOrigin(Env.apiBaseUrl, allowHttp: true);
      expect(await resolveApiBaseUrl(null), builtIn);
      expect(await resolveApiBaseUrl(_FakeSource(''), allowHttp: false), builtIn);
      expect(await resolveApiBaseUrl(_FakeSource('http://evil.example.com'), allowHttp: false), builtIn);
    });
  });

  group('live updates', () {
    test('a published address is applied to the API client without recreating it', () async {
      final source = _FakeSource();
      final c = _container(source);
      final client = c.read(apiClientProvider);
      expect(client.dio.options.baseUrl, 'https://old.example.com/api/v1');

      source.controller.add('https://new.example.com');
      await pumpEventQueue();

      expect(c.read(apiBaseUrlProvider), 'https://new.example.com');
      expect(identical(c.read(apiClientProvider), client), isTrue);
      expect(client.dio.options.baseUrl, 'https://new.example.com/api/v1');
    });

    test('invalid or empty published values are ignored', () async {
      final source = _FakeSource();
      final c = _container(source);
      final client = c.read(apiClientProvider);

      for (final bad in ['', 'http://plain.example.com', 'https://x.example.com/path', null]) {
        source.controller.add(bad);
      }
      await pumpEventQueue();

      expect(c.read(apiBaseUrlProvider), 'https://old.example.com');
      expect(client.dio.options.baseUrl, 'https://old.example.com/api/v1');
    });

    test('an error on the update stream keeps the current address', () async {
      final source = _FakeSource();
      final c = _container(source);
      c.read(apiClientProvider);

      source.controller.addError(StateError('realtime closed'));
      await pumpEventQueue();

      expect(c.read(apiBaseUrlProvider), 'https://old.example.com');
    });
  });
}
