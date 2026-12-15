import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'models.dart';

Future<void> exportPdf(Project pr) async {
  final reg =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: reg, bold: bold));

  final d = DateTime.now();
  final date =
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  final head = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  final headBg = const pw.BoxDecoration(color: PdfColors.grey300);

  pw.Widget heading(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
        child: pw.Text(t,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      );

  final areaRows = [
    for (var i = 0; i < pr.items.length; i++)
      [
        '${i + 1}',
        pr.items[i].name,
        fmt(pr.items[i].l),
        fmt(pr.items[i].w),
        fmt(pr.items[i].k),
        pr.items[i].area.toStringAsFixed(2),
      ],
    ['', 'Tổng diện tích xây dựng', '', '', '', pr.totalArea.toStringAsFixed(2)],
  ];

  final costRows = [
    [
      'Thiết kế',
      '${money(pr.designPrice)}/m²',
      money(pr.designCost),
    ],
    [
      'Xây dựng',
      '${money(pr.buildPrice)}/m²',
      money(pr.buildCost),
    ],
    for (final e in pr.extras) [e.name, '', money(e.amount)],
  ];

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (c) => [
      pw.Text('BÁO GIÁ XÂY DỰNG',
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      pw.Text('Công trình / khách hàng: ${pr.title}'),
      pw.Text('Ngày lập: $date'),
      heading('1. Diện tích xây dựng'),
      pw.TableHelper.fromTextArray(
        headers: ['STT', 'Hạng mục', 'Dài (m)', 'Rộng (m)', 'Hệ số', 'Diện tích (m²)'],
        data: areaRows,
        headerStyle: head,
        headerDecoration: headBg,
        cellAlignments: {
          0: pw.Alignment.center,
          1: pw.Alignment.centerLeft,
          2: pw.Alignment.centerRight,
          3: pw.Alignment.centerRight,
          4: pw.Alignment.centerRight,
          5: pw.Alignment.centerRight,
        },
        columnWidths: {
          0: const pw.FixedColumnWidth(32),
          1: const pw.FlexColumnWidth(3),
          2: const pw.FlexColumnWidth(1),
          3: const pw.FlexColumnWidth(1),
          4: const pw.FlexColumnWidth(1),
          5: const pw.FlexColumnWidth(1.5),
        },
      ),
      heading('2. Chi phí'),
      pw.TableHelper.fromTextArray(
        headers: ['Hạng mục', 'Đơn giá', 'Thành tiền'],
        data: costRows,
        headerStyle: head,
        headerDecoration: headBg,
        cellAlignments: {
          0: pw.Alignment.centerLeft,
          1: pw.Alignment.centerRight,
          2: pw.Alignment.centerRight,
        },
      ),
      pw.SizedBox(height: 12),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('TỔNG CỘNG: ${money(pr.grand)}',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      ),
    ],
  ));

  var safe = pr.name.replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '').trim();
  if (safe.isEmpty) safe = 'cong-trinh';
  await Printing.sharePdf(
      bytes: await doc.save(), filename: 'bao-gia-${safe.replaceAll(' ', '-')}.pdf');
}
