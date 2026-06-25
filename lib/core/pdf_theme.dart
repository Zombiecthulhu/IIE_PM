import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Cached Unicode-capable PDF theme.
///
/// The PDF default (Helvetica) has no glyphs for em/en dashes, ellipsis, curly
/// quotes, accented names, etc., which render as broken "tofu" boxes and spam
/// `Unable to find a font to draw ...` warnings. Noto Sans covers them.
pw.ThemeData? _cached;
bool _attempted = false;

/// Returns a Unicode font theme, or null if the fonts can't be loaded (e.g.
/// offline) — callers then fall back to the built-in font.
Future<pw.ThemeData?> pdfUnicodeTheme() async {
  if (_cached != null || _attempted) return _cached;
  _attempted = true;
  try {
    final base = await PdfGoogleFonts.notoSansRegular();
    final bold = await PdfGoogleFonts.notoSansBold();
    final italic = await PdfGoogleFonts.notoSansItalic();
    final boldItalic = await PdfGoogleFonts.notoSansBoldItalic();
    _cached = pw.ThemeData.withFont(
      base: base,
      bold: bold,
      italic: italic,
      boldItalic: boldItalic,
      fontFallback: [base],
    );
  } catch (_) {
    _cached = null;
  }
  return _cached;
}
