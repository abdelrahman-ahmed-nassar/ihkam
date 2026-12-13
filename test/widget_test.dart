import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam_mobile/main.dart';
import 'package:qcf_quran/qcf_quran.dart';

void main() {
  testWidgets('renders PageviewQuran inside MyApp', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.byType(PageviewQuran), findsOneWidget);
  });
}
