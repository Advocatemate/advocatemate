import 'package:advocatemate/features/pdf_viewer/pdf_viewer_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('office PDF request: generated, dated, named', () {
    final r = PdfRequest.fromQuery({'kind': 'office', 'date': '2026-11-30'});
    expect(r.path, '/office/report.pdf');
    expect(r.query, {'date': '2026-11-30'});
    expect(r.isGenerated, isTrue);
    expect(r.downloadName, 'AdvocateMate-Office-Report-2026-11-30.pdf');
  });
}
