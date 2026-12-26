import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

class ReportExportLine {
  final String label;
  final double amount;
  final bool isBold;

  ReportExportLine({
    required this.label,
    required this.amount,
    this.isBold = false,
  });
}

class ExportService {
  /// Generates an A4 PDF report with Company Header (Name, TIN, VAT, Address) and opens Print/PDF preview.
  static Future<void> exportAndPrintPdf({
    required Map<String, dynamic>? company,
    required String reportTitle,
    required String periodLabel,
    required List<ReportExportLine> lines,
  }) async {
    final pdf = pw.Document();

    String compName = company?['name'] ?? 'Company Name Not Configured';
    String tin = company?['tin_no'] ?? '-';
    String vatReg = company?['vat_reg_no'] ?? '-';
    String category = company?['category'] ?? 'Category A';
    String address = company?['address'] ?? '';
    String phone = company?['phone_no'] ?? '';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context context) {
          return [
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 10),
              decoration: const pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(width: 1.5, color: PdfColors.teal900)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    compName.toUpperCase(),
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text('TIN No: $tin   |   VAT Reg No: $vatReg   |   Taxpayer: $category', style: const pw.TextStyle(fontSize: 10)),
                  if (address.isNotEmpty || phone.isNotEmpty)
                    pw.Text('Address: $address   |   Tel: $phone', style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700)),
                  pw.SizedBox(height: 8),
                  pw.Text(reportTitle, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                  pw.Text(periodLabel, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.teal50),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Account / Tax Description', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Align(
                        alignment: pw.Alignment.centerRight,
                        child: pw.Text('Amount (ETB)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                      ),
                    ),
                  ],
                ),
                ...lines.map((line) {
                  return pw.TableRow(
                    decoration: line.isBold ? const pw.BoxDecoration(color: PdfColors.grey100) : null,
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                        child: pw.Text(
                          line.label,
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: line.isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                        child: pw.Align(
                          alignment: pw.Alignment.centerRight,
                          child: pw.Text(
                            line.amount.toStringAsFixed(2),
                            style: pw.TextStyle(
                              fontSize: 9.5,
                              fontWeight: line.isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Generated by EthioTax & IFRS Accounting System  |  Printed on: ${DateTime.now().toString().split('.').first}',
              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: '${reportTitle.replaceAll(' ', '_')}.pdf',
    );
  }
    /// Generates an Excel (.xlsx) file and opens the share/save dialog.
  static Future<void> exportToExcel({
    required Map<String, dynamic>? company,
    required String reportTitle,
    required String periodLabel,
    required List<ReportExportLine> lines,
  }) async {
    var excel = Excel.createExcel();
    Sheet sheetObject = excel['Report'];
    excel.delete('Sheet1');

    String compName = company?['name'] ?? 'Company Name';
    String tin = company?['tin_no'] ?? '-';
    String vatReg = company?['vat_reg_no'] ?? '-';

    sheetObject.appendRow([TextCellValue(compName)]);
    sheetObject.appendRow([TextCellValue('TIN: $tin | VAT Reg: $vatReg')]);
    sheetObject.appendRow([TextCellValue(reportTitle)]);
    sheetObject.appendRow([TextCellValue(periodLabel)]);
    sheetObject.appendRow([TextCellValue('')]);
    sheetObject.appendRow([TextCellValue('Description'), TextCellValue('Amount (ETB)')]);

    for (var line in lines) {
      sheetObject.appendRow([
        TextCellValue(line.label),
        DoubleCellValue(double.parse(line.amount.toStringAsFixed(2))),
      ]);
    }
        final dir = await getApplicationDocumentsDirectory();
    final safeTitle = reportTitle.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    final filePath = '${dir.path}/$safeTitle.xlsx';
    final fileBytes = excel.save();

    if (fileBytes != null) {
      File(filePath)
        ..createSync(recursive: true)
        ..writeAsBytesSync(fileBytes);
      await Share.shareXFiles([XFile(filePath)], text: '$compName - $reportTitle');
    }
  }
}
