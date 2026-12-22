// The PDF fonts are Latin-1 only: anything else must become a plain form or
// go, because a character the font lacks fails the whole export.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/pdf_report_service.dart';

void main() {
  test('typed quotes, dashes and line breaks keep a plain form', () {
    expect(PdfReportService.printable('l’ultima “serie”'), 'l\'ultima "serie"');
    expect(PdfReportService.printable('a – b — c • d'), 'a - b - c - d');
    expect(PdfReportService.printable('one\r\ntwo…'), 'one two...');
  });

  test('accents stay, emoji and control characters go', () {
    expect(PdfReportService.printable('più 💪forte\u0007\u0085'), 'più forte');
  });
}
