import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

pw.ThemeData? _theme;

Future<pw.ThemeData> pdfTheme() async {
  if (_theme != null) return _theme!;
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Lato-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Lato-Bold.ttf'));
  return _theme = pw.ThemeData.withFont(base: regular, bold: bold);
}
