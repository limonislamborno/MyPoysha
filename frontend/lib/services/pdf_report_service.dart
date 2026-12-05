import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:bangla_pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../core/ui_utils.dart';

class PdfReportService {
  static Future<void> generateAndDownloadStatement({
    required BuildContext context,
    required String month,
    required Map<String, dynamic> statementData,
    required String lang,
  }) async {
    final doc = pw.Document();

    final mainFont = pw.Font.helvetica();
    final boldFont = pw.Font.helveticaBold();

    final double openingBalance = double.tryParse(statementData['openingBalance']?.toString() ?? '0') ?? 0;
    final double totalIncome = double.tryParse(statementData['totalIncome']?.toString() ?? '0') ?? 0;
    final double totalExpense = double.tryParse(statementData['totalExpense']?.toString() ?? '0') ?? 0;
    final double netBalance = double.tryParse(statementData['netBalance']?.toString() ?? '0') ?? 0;

    final List<dynamic> allTransactions = statementData['transactions'] as List<dynamic>? ?? [];
    final List<dynamic> outsideBalanceLoans = statementData['outsideBalanceLoans'] as List<dynamic>? ?? [];

    final incomeTransactions = allTransactions.where((t) => t['type'] == 'income').toList();
    final expenseTransactions = allTransactions.where((t) => t['type'] == 'expense').toList();

    DateTime? parsedMonth;
    try {
      final parts = month.split('-');
      if (parts.length == 2) {
        parsedMonth = DateTime(int.parse(parts[0]), int.parse(parts[1]));
      }
    } catch (_) {}

    final monthTitle = parsedMonth != null
        ? UiUtils.formatMonthYear(parsedMonth, lang)
        : month;

    final primaryColor = PdfColor.fromHex('#5A2A6B');
    final goldColor = PdfColor.fromHex('#D4AF37');
    final incomeColor = PdfColor.fromHex('#2FBF9F');
    final expenseColor = PdfColor.fromHex('#FF6F61');
    final lightBg = PdfColor.fromHex('#FBF8F5');
    final textDark = PdfColor.fromHex('#2A1240');

    pw.MemoryImage? logoImage;
    try {
      final iconByteData = await rootBundle.load('assets/app_icon.png');
      logoImage = pw.MemoryImage(iconByteData.buffer.asUint8List());
    } catch (_) {}

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: mainFont, bold: boldFont),
        header: (context) => _buildHeader(
          monthTitle: monthTitle,
          primaryColor: primaryColor,
          goldColor: goldColor,
          textDark: textDark,
          mainFont: mainFont,
          boldFont: boldFont,
          lang: lang,
          logoImage: logoImage,
        ),
        footer: (context) => _buildFooter(context, mainFont, lang),
        build: (context) => [
          pw.SizedBox(height: 12),
          // 4 Summary Metrics Cards (Top Summary)
          _buildSummaryCards(
            openingBalance: openingBalance,
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            netBalance: netBalance,
            incomeColor: incomeColor,
            expenseColor: expenseColor,
            goldColor: goldColor,
            lightBg: lightBg,
            textDark: textDark,
            mainFont: mainFont,
            boldFont: boldFont,
            lang: lang,
          ),
          pw.SizedBox(height: 24),

          // ==========================================
          // SECTION 1: INCOME DETAILS (আয়ের আলাদা বিবরণ)
          // ==========================================
          _buildSectionHeader(
            title: lang == 'bn' ? '১. আয়ের বিস্তারিত বিবরণ' : '1. Income Details',
            accentColor: incomeColor,
            boldFont: boldFont,
          ),
          pw.SizedBox(height: 10),

          _buildDedicatedTransactionsTable(
            transactions: incomeTransactions,
            accentColor: incomeColor,
            isIncome: true,
            lightBg: lightBg,
            mainFont: mainFont,
            boldFont: boldFont,
            lang: lang,
          ),
          pw.SizedBox(height: 8),
          _buildSubtotalBar(
            label: lang == 'bn' ? 'সর্বমোট আয়' : 'Total Income',
            amount: totalIncome,
            color: incomeColor,
            mainFont: mainFont,
            boldFont: boldFont,
            lang: lang,
          ),
          pw.SizedBox(height: 24),

          // ==========================================
          // SECTION 2: COST / EXPENSE DETAILS (খরচের আলাদা বিবরণ)
          // ==========================================
          _buildSectionHeader(
            title: lang == 'bn' ? '২. খরচের বিস্তারিত বিবরণ' : '2. Expense Details',
            accentColor: expenseColor,
            boldFont: boldFont,
          ),
          pw.SizedBox(height: 10),

          _buildDedicatedTransactionsTable(
            transactions: expenseTransactions,
            accentColor: expenseColor,
            isIncome: false,
            lightBg: lightBg,
            mainFont: mainFont,
            boldFont: boldFont,
            lang: lang,
          ),
          pw.SizedBox(height: 8),
          _buildSubtotalBar(
            label: lang == 'bn' ? 'সর্বমোট খরচ' : 'Total Cost',
            amount: totalExpense,
            color: expenseColor,
            mainFont: mainFont,
            boldFont: boldFont,
            lang: lang,
          ),

          if (outsideBalanceLoans.isNotEmpty) ...[
            pw.SizedBox(height: 24),
            // ==========================================
            // SECTION 3: OUTSIDE MAIN BALANCE LOANS
            // ==========================================
            _buildSectionHeader(
              title: lang == 'bn'
                  ? '৩. মূল ব্যালেন্সের বাইরের ধার-দেনা (Loan Summary)'
                  : '3. Loan Summary (Outside Main Balance)',
              accentColor: primaryColor,
              boldFont: boldFont,
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              lang == 'bn'
                  ? 'এই এন্ট্রিগুলো মূল পকেট ব্যালেন্সে যোগ বা বিয়োগ করা হয়নি; শুধু হিসাব রাখার জন্য দেখানো হয়েছে।'
                  : 'These entries do not affect your Main Pocket Balance and are listed for reference only.',
              style: pw.TextStyle(font: mainFont, fontSize: 8.5, color: PdfColors.grey600),
            ),
            pw.SizedBox(height: 8),
            _buildOutsideLoansTable(
              entries: outsideBalanceLoans,
              primaryColor: primaryColor,
              lightBg: lightBg,
              mainFont: mainFont,
              boldFont: boldFont,
              lang: lang,
            ),
          ],
        ],
      ),
    );

    final monthYearStr = parsedMonth != null
        ? DateFormat('MMMM-yyyy').format(parsedMonth)
        : month;
    final fileName = 'MyPoysha $monthYearStr Summery Report.pdf';

    await Printing.layoutPdf(
      name: fileName,
      onLayout: (format) async => doc.save(),
    );
  }

  static pw.Widget _buildHeader({
    required String monthTitle,
    required PdfColor primaryColor,
    required PdfColor goldColor,
    required PdfColor textDark,
    required pw.Font mainFont,
    required pw.Font boldFont,
    required String lang,
    pw.MemoryImage? logoImage,
  }) {
    final nowFormatted = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final displayDate = lang == 'bn' ? UiUtils.toBangla(nowFormatted, 'bn') : nowFormatted;

    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 12),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 1)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImage != null) ...[
                pw.Container(
                  width: 34,
                  height: 34,
                  margin: const pw.EdgeInsets.only(right: 10),
                  child: pw.ClipRRect(
                    horizontalRadius: 7,
                    verticalRadius: 7,
                    child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                  ),
                ),
              ],
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        'MyPoysha',
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 22,
                          color: primaryColor,
                        ),
                      ),
                      if (lang == 'bn') ...[
                        pw.SizedBox(width: 6),
                        pw.Text(
                          '(মাই পয়সা)',
                          style: pw.TextStyle(
                            font: mainFont,
                            fontSize: 14,
                            color: goldColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    lang == 'bn' ? 'মাসিক আর্থিক বিবরণী' : 'Monthly Financial Statement',
                    style: pw.TextStyle(font: mainFont, fontSize: 11, color: PdfColors.grey700),
                  ),
                ],
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: pw.BoxDecoration(
                  color: primaryColor,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Text(
                  monthTitle,
                  style: pw.TextStyle(font: boldFont, fontSize: 12, color: PdfColors.white),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                '${lang == 'bn' ? 'তারিখ' : 'Generated'}: $displayDate',
                style: pw.TextStyle(font: mainFont, fontSize: 9, color: PdfColors.grey600),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSummaryCards({
    required double openingBalance,
    required double totalIncome,
    required double totalExpense,
    required double netBalance,
    required PdfColor incomeColor,
    required PdfColor expenseColor,
    required PdfColor goldColor,
    required PdfColor lightBg,
    required PdfColor textDark,
    required pw.Font mainFont,
    required pw.Font boldFont,
    required String lang,
  }) {
    return pw.Row(
      children: [
        _buildMetricCard(
          title: lang == 'bn' ? 'শুরুর ব্যালেন্স' : 'Opening Bal',
          amount: openingBalance,
          color: PdfColors.grey800,
          lightBg: lightBg,
          mainFont: mainFont,
          boldFont: boldFont,
          lang: lang,
        ),
        pw.SizedBox(width: 8),
        _buildMetricCard(
          title: lang == 'bn' ? 'মোট আয়' : 'Total Income',
          amount: totalIncome,
          color: incomeColor,
          lightBg: lightBg,
          mainFont: mainFont,
          boldFont: boldFont,
          lang: lang,
        ),
        pw.SizedBox(width: 8),
        _buildMetricCard(
          title: lang == 'bn' ? 'মোট খরচ' : 'Total Cost',
          amount: totalExpense,
          color: expenseColor,
          lightBg: lightBg,
          mainFont: mainFont,
          boldFont: boldFont,
          lang: lang,
        ),
        pw.SizedBox(width: 8),
        _buildMetricCard(
          title: lang == 'bn' ? 'পকেটে অবশিষ্ট' : 'Net Balance',
          amount: netBalance,
          color: netBalance < 0 ? expenseColor : goldColor,
          lightBg: lightBg,
          mainFont: mainFont,
          boldFont: boldFont,
          lang: lang,
        ),
      ],
    );
  }

  static pw.Widget _buildMetricCard({
    required String title,
    required double amount,
    required PdfColor color,
    required PdfColor lightBg,
    required pw.Font mainFont,
    required pw.Font boldFont,
    required String lang,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: pw.BoxDecoration(
          color: lightBg,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
          border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(font: mainFont, fontSize: 9.5, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              _formatMoney(amount, lang),
              style: pw.TextStyle(font: boldFont, fontSize: 13, color: color),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildSectionHeader({
    required String title,
    required PdfColor accentColor,
    required pw.Font boldFont,
  }) {
    final lightBg = accentColor == PdfColor.fromHex('#2FBF9F')
        ? PdfColor.fromHex('#EBF9F5')
        : PdfColor.fromHex('#FDF1EF');

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(
        color: lightBg,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(color: accentColor, width: 1),
      ),
      child: pw.Row(
        children: [
          pw.Container(
            width: 5,
            height: 14,
            decoration: pw.BoxDecoration(color: accentColor, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2))),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            title,
            style: pw.TextStyle(font: boldFont, fontSize: 12.5, color: accentColor),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCategoryTable({
    required List<dynamic> categories,
    required double totalAmount,
    required PdfColor lightBg,
    required pw.Font mainFont,
    required pw.Font boldFont,
    required String lang,
    required bool isIncome,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: lightBg),
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text(lang == 'bn' ? 'ক্যাটাগরি' : 'Category', style: pw.TextStyle(font: boldFont, fontSize: 9.5)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text(lang == 'bn' ? 'পরিমাণ (৳)' : 'Amount (৳)', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: boldFont, fontSize: 9.5)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text(lang == 'bn' ? 'শতকরা (%)' : 'Share (%)', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: boldFont, fontSize: 9.5)),
            ),
          ],
        ),
        ...categories.map((c) {
          final amt = double.tryParse(c['amount']?.toString() ?? '0') ?? 0;
          final pct = totalAmount > 0 ? (amt / totalAmount * 100) : 0.0;
          final rawCat = c['category']?.toString() ?? 'other';
          final name = _getCategoryName(rawCat, lang);
          final pctText = lang == 'bn'
              ? '${UiUtils.toBangla(pct.toStringAsFixed(1), 'bn')} %'
              : '${pct.toStringAsFixed(1)} %';

          return pw.TableRow(
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(name, style: pw.TextStyle(font: mainFont, fontSize: 9)),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(_formatMoney(amt, lang), textAlign: pw.TextAlign.right, style: pw.TextStyle(font: mainFont, fontSize: 9)),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(pctText, textAlign: pw.TextAlign.right, style: pw.TextStyle(font: mainFont, fontSize: 9)),
              ),
            ],
          );
        }),
      ],
    );
  }

  static pw.Widget _buildDedicatedTransactionsTable({
    required List<dynamic> transactions,
    required PdfColor accentColor,
    required bool isIncome,
    required PdfColor lightBg,
    required pw.Font mainFont,
    required pw.Font boldFont,
    required String lang,
  }) {
    if (transactions.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: pw.BoxDecoration(
          color: lightBg,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          border: pw.Border.all(color: PdfColors.grey200, width: 0.5),
        ),
        child: pw.Text(
          lang == 'bn'
              ? (isIncome ? 'এই মাসে কোনো আয়ের লেনদেন নেই।' : 'এই মাসে কোনো খরচের লেনদেন নেই।')
              : (isIncome ? 'No income transactions recorded for this month.' : 'No expense transactions recorded for this month.'),
          style: pw.TextStyle(font: mainFont, fontSize: 9, color: PdfColors.grey600),
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.2), // Date
        1: const pw.FlexColumnWidth(2.0), // Category
        2: const pw.FlexColumnWidth(3.0), // Note
        3: const pw.FlexColumnWidth(1.6), // Amount
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: lightBg),
          children: [
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'তারিখ' : 'Date', style: pw.TextStyle(font: boldFont, fontSize: 9))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'ক্যাটাগরি' : 'Category', style: pw.TextStyle(font: boldFont, fontSize: 9))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'নোট / বিবরণ' : 'Note', style: pw.TextStyle(font: boldFont, fontSize: 9))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'পরিমাণ (৳)' : 'Amount', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: boldFont, fontSize: 9))),
          ],
        ),
        ...transactions.map((t) {
          final amt = double.tryParse(t['amount']?.toString() ?? '0') ?? 0;
          final date = t['date']?.toString() ?? '';
          final rawCat = t['category']?.toString() ?? 'other';
          final catName = lang == 'bn'
              ? (t['categoryNameBn'] ?? _getCategoryName(rawCat, lang))
              : (t['categoryNameEn'] ?? _getCategoryName(rawCat, lang));
          final rawNote = t['note']?.toString() ?? '-';
          final note = rawNote.replaceAll(RegExp(r'\s*\(\s*(null)?\s*\)'), '').trim();
          final displayDate = lang == 'bn' ? UiUtils.toBangla(date, 'bn') : date;

          return pw.TableRow(
            children: [
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(displayDate, style: pw.TextStyle(font: mainFont, fontSize: 8.5))),
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(catName, style: pw.TextStyle(font: mainFont, fontSize: 8.5))),
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(note.isEmpty ? '-' : note, style: pw.TextStyle(font: mainFont, fontSize: 8.5))),
              pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                  _formatMoney(amt, lang, showSign: true, isIncome: isIncome),
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(font: boldFont, fontSize: 8.5, color: accentColor),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  static pw.Widget _buildOutsideLoansTable({
    required List<dynamic> entries,
    required PdfColor primaryColor,
    required PdfColor lightBg,
    required pw.Font mainFont,
    required pw.Font boldFont,
    required String lang,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.2), // Date
        1: const pw.FlexColumnWidth(1.9), // Type
        2: const pw.FlexColumnWidth(2.6), // Person / Note
        3: const pw.FlexColumnWidth(1.4), // Amount
        4: const pw.FlexColumnWidth(1.4), // Due
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: lightBg),
          children: [
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'তারিখ' : 'Date', style: pw.TextStyle(font: boldFont, fontSize: 9))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'ধরন' : 'Type', style: pw.TextStyle(font: boldFont, fontSize: 9))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'ব্যক্তি / বিবরণ' : 'Person / Note', style: pw.TextStyle(font: boldFont, fontSize: 9))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'পরিমাণ (৳)' : 'Amount', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: boldFont, fontSize: 9))),
            pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(lang == 'bn' ? 'বাকি (৳)' : 'Due', textAlign: pw.TextAlign.right, style: pw.TextStyle(font: boldFont, fontSize: 9))),
          ],
        ),
        ...entries.map((e) {
          final date = e['date']?.toString() ?? '';
          final displayDate = lang == 'bn' ? UiUtils.toBangla(date, 'bn') : date;
          final kind = e['kind']?.toString() ?? 'loan_given';
          final typeLabel = _getCategoryName(kind, lang);
          final person = e['personName']?.toString() ?? '-';
          final rawNote = e['note']?.toString().trim() ?? '';
          final noteDisplay = rawNote.isEmpty
              ? person
              : (rawNote == 'Repayment'
                  ? '$person (${lang == 'bn' ? 'পরিশোধ' : 'Repayment'})'
                  : '$person ($rawNote)');
          final amt = double.tryParse(e['amount']?.toString() ?? '0') ?? 0;
          final due = double.tryParse(e['dueAmount']?.toString() ?? '0') ?? 0;

          return pw.TableRow(
            children: [
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(displayDate, style: pw.TextStyle(font: mainFont, fontSize: 8.5))),
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(typeLabel, style: pw.TextStyle(font: mainFont, fontSize: 8.5))),
              pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(noteDisplay, style: pw.TextStyle(font: mainFont, fontSize: 8.5))),
              pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                  _formatMoney(amt, lang),
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(font: boldFont, fontSize: 8.5, color: primaryColor),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(5),
                child: pw.Text(
                  _formatMoney(due, lang),
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    font: boldFont,
                    fontSize: 8.5,
                    color: due > 0 ? PdfColor.fromHex('#C62828') : PdfColor.fromHex('#0F7A59'),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  static pw.Widget _buildSubtotalBar({
    required String label,
    required double amount,
    required PdfColor color,
    required pw.Font mainFont,
    required pw.Font boldFont,
    required String lang,
  }) {
    final lightBg = color == PdfColor.fromHex('#2FBF9F')
        ? PdfColor.fromHex('#EBF9F5')
        : PdfColor.fromHex('#FDF1EF');

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(
        color: lightBg,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(font: boldFont, fontSize: 10, color: color),
          ),
          pw.Text(
            _formatMoney(amount, lang),
            style: pw.TextStyle(font: boldFont, fontSize: 11, color: color),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context context, pw.Font font, String lang) {
    final pageStr = lang == 'bn'
        ? 'পৃষ্ঠা ${UiUtils.toBangla(context.pageNumber.toString(), 'bn')} / ${UiUtils.toBangla(context.pagesCount.toString(), 'bn')}'
        : 'Page ${context.pageNumber} of ${context.pagesCount}';
    final credit = lang == 'bn'
        ? 'মাই পয়সা (MyPoysha) দ্বারা প্রস্তুতকৃত'
        : 'Generated securely by MyPoysha';

    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(credit, style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.grey500)),
          pw.Text(pageStr, style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.grey500)),
        ],
      ),
    );
  }

  static String _formatMoney(double amount, String lang, {bool showSign = false, bool isIncome = true}) {
    final absAmount = amount.abs();
    final formatted = NumberFormat("#,##0", "en_US").format(absAmount);
    final withSymbol = '৳ $formatted';
    final localized = lang == 'bn' ? UiUtils.toBangla(withSymbol, 'bn') : withSymbol;
    if (!showSign) {
      return (amount < 0 ? '-' : '') + localized;
    }
    return '${isIncome ? '+' : '-'}$localized';
  }

  static String _getCategoryName(String cat, String lang) {
    const Map<String, Map<String, String>> names = {
      'food': {'bn': 'খাবার', 'en': 'Food'},
      'rent': {'bn': 'বাসাভাড়া', 'en': 'Rent'},
      'transport': {'bn': 'যাতায়াত', 'en': 'Transport'},
      'bills': {'bn': 'বিল', 'en': 'Bills'},
      'shopping': {'bn': 'কেনাকাটা', 'en': 'Shopping'},
      'health': {'bn': 'স্বাস্থ্য', 'en': 'Health'},
      'education': {'bn': 'শিক্ষা', 'en': 'Education'},
      'family_support': {'bn': 'বাড়ি / পরিবার', 'en': 'Home / Family'},
      'tour': {'bn': 'ভ্রমণ / বাড়ি যাওয়া', 'en': 'Tour / Travel'},
      'personal': {'bn': 'টুকিটাকি / ব্যক্তিগত', 'en': 'Personal / Pocket'},
      'other': {'bn': 'অন্যান্য', 'en': 'Other'},
      'loan_given': {'bn': 'ধার দেওয়া', 'en': 'Loan Given'},
      'loan_repay_expense': {'bn': 'ধার শোধ করলাম', 'en': 'Loan Repaid (Expense)'},
      'salary': {'bn': 'বেতন', 'en': 'Salary'},
      'business': {'bn': 'ব্যবসা', 'en': 'Business'},
      'tada': {'bn': 'টিএ/ডিএ', 'en': 'TA/DA'},
      'tuition': {'bn': 'টিউশন', 'en': 'Tuition'},
      'other_income': {'bn': 'অন্যান্য আয়', 'en': 'Other Income'},
      'loan_taken': {'bn': 'ধার নেওয়া', 'en': 'Loan Taken'},
      'loan_repay_income': {'bn': 'ধার ফেরত পেলাম', 'en': 'Loan Repaid (Income)'},
      'prev_month_income': {'bn': 'গত মাসের ব্যালেন্স', 'en': 'Previous Month Balance'},
      'prev_month_expense': {'bn': 'গত মাসের ঘাটতি', 'en': 'Previous Month Deficit'},
    };
    return names[cat]?[lang] ?? cat;
  }
}
