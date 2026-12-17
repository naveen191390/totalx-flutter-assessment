import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:totalx_software/core/network/api_client.dart';
import 'package:totalx_software/services/auth_service.dart';
import 'package:totalx_software/services/user_service.dart';
import 'package:totalx_software/viewmodels/auth_viewmodel.dart';
import 'package:totalx_software/viewmodels/user_viewmodel.dart';
import 'package:totalx_software/views/auth/loginview.dart';

void main() {
  testWidgets('App launches to login view', (WidgetTester tester) async {
    final apiClient = ApiClient();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthViewModel(AuthService(apiClient))),
          ChangeNotifierProvider(create: (_) => UserViewModel(UserService(apiClient))),
        ],
        child: const MaterialApp(home: LoginView()),
      ),
    );

    expect(find.text('TOTALX'), findsOneWidget);
    expect(find.text('Welcome Back!'), findsOneWidget);
  });
}
