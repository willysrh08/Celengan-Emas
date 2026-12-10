import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/gold_transaction.dart';
import '../pages/common.dart';

/// Service untuk membuat dan membagikan/mencetak laporan PDF riwayat transaksi.
class TransactionPdfService {
  TransactionPdfService._();

  static Future<void> exportAndShare({
    required GoldTransactionSummary summary,
    required List<GoldTransaction> transactions,
    String ownerName = 'Pengguna Celengan Emas',
  }) async {
    final doc = pw.Document();
    final now = DateTime.now();
    final printDate =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#121315'),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'CELENGAN EMAS',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#F2CA50'),
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Laporan Riwayat Transaksi Emas',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#E3E2E5'),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      ownerName,
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#E3E2E5'),
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Dicetak: $printDate',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#D0C5AF'),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              pw.Expanded(
                child: _summaryBox(
                  'Total Pembelian',
                  formatRupiah(summary.totalPurchase),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _summaryBox(
                  'Total Penjualan',
                  formatRupiah(summary.totalSale),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _summaryBox(
                  'Jumlah Transaksi',
                  '${transactions.length}',
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          if (transactions.isEmpty)
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 32),
                child: pw.Text(
                  'Belum ada riwayat transaksi untuk ditampilkan.',
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#292A2C'),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              headers: const <String>[
                'Tanggal',
                'Jenis',
                'Keterangan Aset',
                'Berat',
                'Harga/gr',
                'Total Nominal',
              ],
              data: transactions.map((t) {
                final pricePerGram = t.weight > 0 ? t.amount / t.weight : 0;
                return <String>[
                  t.formattedDate,
                  t.type,
                  t.title,
                  '${formatGram(t.weight)} gr',
                  formatRupiah(pricePerGram),
                  formatRupiah(t.amount),
                ];
              }).toList(),
            ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: 'laporan_transaksi_celengan_emas.pdf',
    );
  }

  static pw.Widget _summaryBox(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
