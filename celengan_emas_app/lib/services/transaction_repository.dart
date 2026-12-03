import '../models/gold_transaction.dart';
import 'api_service.dart';

/// Repository untuk membaca riwayat transaksi emas pengguna.
class TransactionRepository {
  const TransactionRepository();

  Future<GoldTransactionSummary> fetchTransactions({String? type}) async {
    final query = <String, String>{};
    if (type != null && type.isNotEmpty && type != 'Semua') {
      query['type'] = type;
    }

    final payload = await ApiService.getJson(
      '/transactions',
      queryParameters: query.isEmpty ? null : query,
    );
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException('Data transaksi tidak valid.');
    }
    return GoldTransactionSummary.fromJson(Map<String, dynamic>.from(data));
  }
}
