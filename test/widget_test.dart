import 'package:flutter_test/flutter_test.dart';
import 'package:scam_detector/main.dart';

void main() {
  testWidgets('renders the runtime feasibility benchmark shell', (tester) async {
    await tester.pumpWidget(const App());

    expect(find.text('Runtime Feasibility'), findsOneWidget);
    expect(find.text('ONNX Runtime Feasibility Benchmark'), findsNothing);
  });
}
