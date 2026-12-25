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
  final bool isSectionHeader;

  ReportExportLine({
    required this.label,
    required this.amount,
    this.isBold = false,
    this.isSectionHeader = false,
  });
}

class ExportService {
  
    static Future<void> exportAndPrintPdf({
    required Map<String, dynamic>? company,
    required String reportTitle,
    required String periodLabel,
    required List<ReportExportLine> lines,
  }) async {
    final pdf = pw.Document();

    String compName = (company?['name'] as String?) ?? 'COMPANY NAME';
    String tinNo = (company?['tin_no'] as String?) ?? 'N/A';
    String vatNo = (company?['vat_reg_no'] as String?) ?? 'N/A';
    String category = (company?['category'] as String?) ?? 'Category A';
    String address = (company?['address'] as String?) ?? '';
    String phone = (company?['phone_no'] as String?) ?? '';
    String printDate = DateTime.now().toIso8601String().substring(0, 10);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context context) {
          return [
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.teal800, width: 1.5),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'MINISTRY OF REVENUE (MoR) / IFRS OFFICIAL REPORT',
                    style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    compName.toUpperCase(),
                    style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900),
                  ),
                  pw.Text(
                    'TIN: $tinNo  |  VAT Reg No: $vatNo  |  $category',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  if (address.isNotEmpty || phone.isNotEmpty)
                    pw.Text('Address: $address  |  Tel: $phone', style: const pw.TextStyle(fontSize: 9)),
                  pw.Divider(thickness: 1),
                  pw.Text(
                    reportTitle,
                    style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.indigo900),
                  ),
                  pw.Text(periodLabel, style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('Generated Date: $printDate', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.teal50),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Account / Tax Line Description', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Amount (ETB)', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    ),
                  ],
                ),
                ...lines.map((line) {
                  if (line.isSectionHeader) {
                    return pw.TableRow(
                      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(line.label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10, color: PdfColors.indigo900)),
                        ),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('')),
                      ],
                    );
                  }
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
                        child: pw.Text(
                          line.amount.toStringAsFixed(2),
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: line.isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            pw.SizedBox(height: 24),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Prepared By: ______________________', style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text('Approved By & Stamp: ______________________', style: const pw.TextStyle(fontSize: 9.5)),
              ],
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: '${reportTitle.replaceAll(' ', '_')}_$printDate.pdf',
    );
    }
    static Future<void> exportToExcel({
    required Map<String, dynamic>? company,
    required String reportTitle,
    required String periodLabel,
    required List<ReportExportLine> lines,
  }) async {
    var excel = Excel.createExcel();
    Sheet sheet = excel['Report'];
    excel.delete('Sheet1');

    String compName = (company?['name'] as String?) ?? 'COMPANY NAME';
    String tinNo = (company?['tin_no'] as String?) ?? 'N/A';
    String vatNo = (company?['vat_reg_no'] as String?) ?? 'N/A';
    String category = (company?['category'] as String?) ?? 'Category A';
    String printDate = DateTime.now().toIso8601String().substring(0, 10);

    sheet.appendRow([TextCellValue(compName.toUpperCase())]);
    sheet.appendRow([TextCellValue('TIN: $tinNo | VAT Reg: $vatNo | $category')]);
    sheet.appendRow([TextCellValue(reportTitle)]);
    sheet.appendRow([TextCellValue(periodLabel)]);
    sheet.appendRow([TextCellValue('Report Date: $printDate')]);
    sheet.appendRow([TextCellValue('')]);
    sheet.appendRow([TextCellValue('Description'), TextCellValue('Amount (ETB)')]);

    for (var line in lines) {
      if (line.isSectionHeader) {
        sheet.appendRow([TextCellValue(line.label), TextCellValue('')]);
      } else {
        sheet.appendRow([
          TextCellValue(line.label),
          DoubleCellValue(double.parse(line.amount.toStringAsFixed(2))),
        ]);
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    String safeTitle = reportTitle.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    String filePath = '${dir.path}/${safeTitle}_$printDate.xlsx';
    File file = File(filePath);
    List<int>? fileBytes = excel.save();
    if (fileBytes != null) {
      await file.writeAsBytes(fileBytes, flush: true);
      await Share.shareXFiles(
        [XFile(filePath)],
        text: '$compName - $reportTitle ($periodLabel)',
      );
    }
  }
}
