import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:celengan_emas_app/main.dart';
import 'package:celengan_emas_app/pages/auth/login.dart';
import 'package:celengan_emas_app/pages/auth/signup_page.dart';
import 'package:celengan_emas_app/pages/auth/welcome_page.dart'
    as services_welcome;

class _FakeHttpResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeHttpResponse(this.statusCode, String body)
    : _bytes = utf8.encode(body);

  @override
  final int statusCode;
  final List<int> _bytes;

  @override
  int get contentLength => _bytes.length;

  @override
  String get reasonPhrase => 'OK';

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => true;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  String? value(String name) =>
      name.toLowerCase() == 'content-type' ? 'application/json' : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.uri, this.onRequest);

  @override
  final Uri uri;
  final Future<HttpClientResponse> Function(Uri uri, String body) onRequest;
  final List<int> _bodyBytes = [];

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Encoding encoding = utf8;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool persistentConnection = true;

  @override
  void add(List<int> data) => _bodyBytes.addAll(data);

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.addAll(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() =>
      onRequest(uri, utf8.decode(_bodyBytes));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.onRequest);

  final Future<HttpClientResponse> Function(Uri uri, String body) onRequest;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpClientRequest(url, onRequest);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (call) async => null,
      );

  testWidgets('app always opens on the welcome page', (tester) async {
    await tester.pumpWidget(const CelenganEmasApp());

    expect(find.byType(services_welcome.WelcomePage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('welcome page opens the login page without auto-login', (
    tester,
  ) async {
    await tester.pumpWidget(const CelenganEmasApp());

    await tester.tap(find.text('Masuk ke Akun'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('signup page sends email otp and starts resend cooldown', (
    tester,
  ) async {
    final recordedRequests = <String>[];

    await HttpOverrides.runZoned(
      () async {
        await tester.pumpWidget(const MaterialApp(home: SignUpPage()));

        await tester.ensureVisible(find.text('Email'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Email'));
        await tester.pump();

        expect(find.text('Kirim Kode OTP via Email'), findsOneWidget);
        expect(find.text('Kirim Ulang'), findsOneWidget);

        final emailField = find.widgetWithText(
          TextField,
          'Contoh: nama@email.com',
        );
        await tester.ensureVisible(emailField);
        await tester.pumpAndSettle();
        await tester.enterText(emailField, 'aqwila@example.com');
        await tester.pumpAndSettle();

        final sendOtpButton = find.text('Kirim Kode OTP via Email');
        await tester.ensureVisible(sendOtpButton);
        await tester.pumpAndSettle();
        await tester.tap(sendOtpButton);
        await tester.pumpAndSettle();

        expect(recordedRequests, hasLength(1));
        expect(recordedRequests.first, contains('/api/send-otp'));
        expect(recordedRequests.first, contains('type=email'));
        expect(find.text('Kirim Ulang (60s)'), findsOneWidget);
      },
      createHttpClient: (_) => _FakeHttpClient((uri, body) async {
        recordedRequests.add('${uri.path}?$body');
        return _FakeHttpResponse(
          200,
          jsonEncode({
            'success': true,
            'message': 'Kode OTP dikirim ke aqwila@example.com.',
            'data': {
              'target': 'aqwila@example.com',
              'type': 'email',
              'expires_in_seconds': 300,
              'resend_cooldown_seconds': 60,
            },
          }),
        );
      }),
    );
  });
}
