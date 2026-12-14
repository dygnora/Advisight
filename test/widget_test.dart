import 'package:advisight/app.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'AdvisightApp displays configuration screen when initError is set',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: AdvisightApp(
            initError: 'SUPABASE_URL belum diisi.',
            skipSplash: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppConstants.appName), findsOneWidget);
      expect(find.text('Konfigurasi Supabase Diperlukan'), findsOneWidget);
      expect(find.text('SUPABASE_URL belum diisi.'), findsOneWidget);
    },
  );
}
