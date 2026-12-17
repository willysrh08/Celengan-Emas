import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:celengan_emas_app/main.dart';
import 'package:celengan_emas_app/models/gold_asset.dart';
import 'package:celengan_emas_app/models/gold_market_price.dart';
import 'package:celengan_emas_app/models/gold_transaction.dart';
import 'package:celengan_emas_app/services/gold_asset_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
  _FakeHttpClientRequest(this.method, this.uri, this.onRequest);

  @override
  final String method;
  @override
  final Uri uri;
  final Future<HttpClientResponse> Function(String method, Uri uri, String body)
      onRequest;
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
      onRequest(method, uri, utf8.decode(_bodyBytes));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.onRequest);

  final Future<HttpClientResponse> Function(String method, Uri uri, String body)
      onRequest;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpClientRequest(method, url, onRequest);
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
        (call) async {
          if (call.method == 'read') {
            return 'test-sanctum-token';
          }
          return null;
        },
      );

  test('models serialize and deserialize JSON cleanly', () {
    final portfolio = GoldPortfolio.fromJson({
      'gold_price_per_gram': 1350000,
      'price_change_percent': 1.2,
      'total_weight': 10.0,
      'total_purchase_price': 13000000,
      'total_estimated_value': 13500000,
      'estimated_profit': 500000,
      'profit_percent': 3.8,
      'composition': {
        'PT Aneka Tambang Tbk (ANTAM)': {'weight': 10.0, 'percentage': 100.0},
      },
      'assets': [
        {
          'id': 7,
          'name': 'Antam 10g',
          'category': 'PT Aneka Tambang Tbk (ANTAM)',
          'weight': 10.0,
          'pieces': 1,
          'purchase_price': 13000000,
          'purchase_date': '2026-01-12',
          'location': 'Brankas',
          'serial': 'SN-1',
        },
      ],
    });

    expect(portfolio.assets, hasLength(1));
    expect(portfolio.assets.first.formattedPurchaseDate, '12 Jan 2026');
    expect(portfolio.toJson()['gold_price_per_gram'], 1350000);

    final tx = GoldTransactionSummary.fromJson({
      'total_purchase': 13000000,
      'total_sale': 0,
      'transactions': [
        {
          'id': 1,
          'gold_asset_id': 7,
          'title': 'Antam 10g',
          'type': 'Pembelian',
          'weight': 10.0,
          'amount': 13000000,
          'transaction_date': '2026-01-12',
        },
      ],
    });
    expect(tx.transactions.first.isPurchase, isTrue);
    expect(tx.transactions.first.formattedDate, '12 Jan 2026');

    final market = GoldMarketPrice.fromJson({
      'range': '1B',
      'price_per_gram_24k': 1350000,
      'buyback_price': 1300000,
      'change_percent': 1.2,
      'updated_at': '2026-12-03T10:00:00Z',
      'karat_prices': [
        {'karat': 24, 'purity_percent': 100.0, 'price_per_gram': 1350000},
      ],
      'history': [
        {'date': '2026-12-02', 'price': 1340000},
        {'date': '2026-12-03', 'price': 1350000},
      ],
    });
    expect(market.karatPrices.first.karat, 24);
    expect(market.history, hasLength(2));
  });

  testWidgets('HomeScreen loads live API data across tabs without dummy values', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final assets = <Map<String, dynamic>>[
      {
        'id': 1,
        'name': 'Antam API 10g',
        'category': 'PT Aneka Tambang Tbk (ANTAM)',
        'weight': 10.0,
        'pieces': 1,
        'purchase_price': 13000000,
        'purchase_date': '2026-11-01',
        'location': 'Brankas API',
        'serial': 'API-001',
      },
    ];

    await HttpOverrides.runZoned(
      () async {
        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Antam API 10g'), findsOneWidget);
        expect(find.text('Rp 13.500.000'), findsOneWidget);

        await tester.tap(find.text('Koleksi Emas'));
        await tester.pumpAndSettle();
        expect(find.text('Antam API 10g'), findsOneWidget);

        await tester.tap(find.text('Transaksi'));
        await tester.pumpAndSettle();
        expect(find.text('Beli Antam API 10g'), findsOneWidget);

        await tester.tap(find.text('Harga Pasar'));
        await tester.pumpAndSettle();
        expect(find.text('Rp 1.350.000'), findsAtLeastNWidgets(1));
      },
      createHttpClient: (_) => _FakeHttpClient((method, uri, body) async {
        if (uri.path.endsWith('/api/user')) {
          return _FakeHttpResponse(
            200,
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 1,
                  'name': 'Budi Santoso',
                  'email': 'budi@example.com',
                },
              },
            }),
          );
        }
        if (uri.path.endsWith('/api/gold-assets') && method == 'GET') {
          return _FakeHttpResponse(
            200,
            jsonEncode({
              'success': true,
              'data': {
                'gold_price_per_gram': 1350000,
                'price_change_percent': 1.1,
                'total_weight': 10.0,
                'total_purchase_price': 13000000,
                'total_estimated_value': 13500000,
                'estimated_profit': 500000,
                'profit_percent': 3.8,
                'composition': {
                  'PT Aneka Tambang Tbk (ANTAM)': {'weight': 10.0, 'percentage': 100.0},
                  'Galeri 24': {'weight': 0.0, 'percentage': 0.0},
                  'UBS Gold': {'weight': 0.0, 'percentage': 0.0},
                  'King Halim & MiniGold': {'weight': 0.0, 'percentage': 0.0},
                  'Lotus Archi': {'weight': 0.0, 'percentage': 0.0},
                },
                'assets': assets,
              },
            }),
          );
        }
        if (uri.path.endsWith('/api/transactions')) {
          return _FakeHttpResponse(
            200,
            jsonEncode({
              'success': true,
              'data': {
                'total_purchase': 13000000,
                'total_sale': 0,
                'transactions': [
                  {
                    'id': 1,
                    'gold_asset_id': 1,
                    'title': 'Beli Antam API 10g',
                    'type': 'Pembelian',
                    'weight': 10.0,
                    'amount': 13000000,
                    'transaction_date': '2026-11-01',
                  },
                ],
              },
            }),
          );
        }
        if (uri.path.endsWith('/api/gold-prices')) {
          return _FakeHttpResponse(
            200,
            jsonEncode({
              'success': true,
              'data': {
                'range': uri.queryParameters['range'] ?? '1B',
                'price_per_gram_24k': 1350000,
                'buyback_price': 1300000,
                'change_percent': 1.1,
                'updated_at': '2026-12-03T10:00:00Z',
                'karat_prices': [
                  {
                    'karat': 24,
                    'purity_percent': 100.0,
                    'price_per_gram': 1350000,
                  },
                ],
                'history': [
                  {'date': '2026-12-02', 'price': 1340000},
                  {'date': '2026-12-03', 'price': 1350000},
                ],
              },
            }),
          );
        }
        return _FakeHttpResponse(404, jsonEncode({'success': false}));
      }),
    );
  });

  test('GoldAssetRepository performs create, update, and delete calls', () async {
    final calls = <String>[];
    const repo = GoldAssetRepository();

    await HttpOverrides.runZoned(
      () async {
        final created = await repo.createAsset(
          const GoldAsset(
            name: 'Antam 5g',
            category: 'PT Aneka Tambang Tbk (ANTAM)',
            weight: 5,
            pieces: 1,
            purchasePrice: 6500000,
            purchaseDate: '2026-12-03',
            location: 'Brankas',
          ),
        );
        expect(created.id, 10);

        final updated = await repo.updateAsset(
          const GoldAsset(
            id: 10,
            name: 'Antam 5g Edit',
            category: 'PT Aneka Tambang Tbk (ANTAM)',
            weight: 6,
            pieces: 1,
            purchasePrice: 7800000,
          ),
        );
        expect(updated.name, 'Antam 5g Edit');

        await repo.deleteAsset(10);
      },
      createHttpClient: (_) => _FakeHttpClient((method, uri, body) async {
        calls.add('$method ${uri.path}');
        if (method == 'POST' && uri.path.endsWith('/api/gold-assets')) {
          return _FakeHttpResponse(
            201,
            jsonEncode({
              'success': true,
              'data': {
                'asset': {
                  'id': 10,
                  'name': 'Antam 5g',
                  'category': 'PT Aneka Tambang Tbk (ANTAM)',
                  'weight': 5.0,
                  'pieces': 1,
                  'purchase_price': 6500000,
                },
              },
            }),
          );
        }
        if (method == 'PUT' && uri.path.endsWith('/api/gold-assets/10')) {
          return _FakeHttpResponse(
            200,
            jsonEncode({
              'success': true,
              'data': {
                'asset': {
                  'id': 10,
                  'name': 'Antam 5g Edit',
                  'category': 'PT Aneka Tambang Tbk (ANTAM)',
                  'weight': 6.0,
                  'pieces': 1,
                  'purchase_price': 7800000,
                },
              },
            }),
          );
        }
        if (method == 'DELETE' && uri.path.endsWith('/api/gold-assets/10')) {
          return _FakeHttpResponse(200, jsonEncode({'success': true}));
        }
        return _FakeHttpResponse(404, jsonEncode({'success': false}));
      }),
    );

    expect(calls, [
      'POST /api/gold-assets',
      'PUT /api/gold-assets/10',
      'DELETE /api/gold-assets/10',
    ]);
  });
}
