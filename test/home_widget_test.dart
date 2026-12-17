import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:totalx_software/core/network/api_client.dart';
import 'package:totalx_software/core/validation/indian_mobile_validator.dart';
import 'package:totalx_software/models/user_model.dart';
import 'package:totalx_software/services/auth_service.dart';
import 'package:totalx_software/services/user_service.dart';
import 'package:totalx_software/viewmodels/auth_viewmodel.dart';
import 'package:totalx_software/viewmodels/user_viewmodel.dart';
import 'package:totalx_software/views/auth/loginview.dart';
import 'package:totalx_software/views/home/add_user_view.dart';
import 'package:totalx_software/views/home/home_view.dart';

const _minimumLoadingMoreDuration = Duration(seconds: 4);

UserModel _user(int id) {
  return UserModel(
    id: id,
    name: 'User $id',
    phoneNumber: '98765432${id.toString().padLeft(2, '0')}',
    age: 20 + (id % 40),
  );
}

class _MultiPageUserService extends UserService {
  _MultiPageUserService({
    required this.totalPages,
    this.gated = false,
    this.onFetch,
  }) : super(ApiClient());

  final int totalPages;
  final bool gated;
  final void Function(int page)? onFetch;

  final List<int> requestedPages = [];
  final List<Completer<UserPage>> pending = [];

  int get fetchCount => requestedPages.length;

  @override
  Future<UserPage> fetchUsers({
    required int page,
    required int limit,
    String search = '',
    String? ageCategory,
  }) async {
    requestedPages.add(page);
    onFetch?.call(page);

    final result = _pageResult(page);
    if (!gated || page == 1) return result;

    final completer = Completer<UserPage>();
    pending.add(completer);
    return completer.future;
  }

  UserPage _pageResult(int page) {
    final hasMore = page < totalPages;
    return UserPage(
      users: List.generate(10, (index) => _user((page - 1) * 10 + index + 1)),
      hasMore: hasMore,
      nextPage: hasMore ? page + 1 : null,
      total: totalPages * 10,
    );
  }

  void completeNext() {
    if (pending.isEmpty) {
      throw StateError('No gated pagination request is waiting.');
    }
    final page = requestedPages.last;
    pending.removeAt(0).complete(_pageResult(page));
  }
}

Future<void> _scrollNearBottom(WidgetTester tester) async {
  final controller = tester.widget<ListView>(find.byType(ListView)).controller!;
  expect(controller.position.maxScrollExtent, greaterThan(200));
  controller.jumpTo(controller.position.maxScrollExtent - 200);
  await tester.pump();
}

class _StaticUserViewModel extends UserViewModel {
  _StaticUserViewModel() : super(UserService(ApiClient())) {
    users.add(
      UserModel(
        id: 1,
        name: 'Ananya Sharma',
        phoneNumber: '9876543210',
        age: 34,
      ),
    );
  }

  @override
  Future<void> refresh() async {}

  @override
  Future<void> loadUsers({bool refresh = false}) async {}
}

void main() {
  test(
    'Indian mobile validator accepts valid numbers and rejects examples',
    () {
      for (final number in [
        '9876543210',
        '7777770000',
        '8123456789',
        '6123456789',
      ]) {
        expect(IndianMobileValidator.isValid(number), isTrue, reason: number);
      }

      for (final number in [
        '5123456789',
        '1234567890',
        '98765',
        '98765abc10',
        '+919876543210',
        ' 9876543210 ',
        '9876543210 ',
        '98 7654 3210',
        '１２３４５６７８９０',
      ]) {
        expect(IndianMobileValidator.isValid(number), isFalse, reason: number);
      }
    },
  );

  testWidgets(
    'login phone field accepts digits only and validates Indian mobile',
    (tester) async {
      final apiClient = ApiClient();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => AuthViewModel(AuthService(apiClient)),
            ),
            ChangeNotifierProvider(
              create: (_) => UserViewModel(UserService(apiClient)),
            ),
          ],
          child: const MaterialApp(home: LoginView()),
        ),
      );

      final field = find.byType(TextFormField);
      await tester.enterText(field, '12a34567');
      expect(tester.widget<TextFormField>(field).controller!.text, '1234567');

      await tester.tap(find.text('Continue'));
      await tester.pump();

      expect(find.text(IndianMobileValidator.message), findsOneWidget);
    },
  );

  testWidgets(
    'add-user phone field accepts digits only and validates Indian mobile',
    (tester) async {
      final viewModel = UserViewModel(UserService(ApiClient()));

      await tester.pumpWidget(
        ChangeNotifierProvider<UserViewModel>.value(
          value: viewModel,
          child: const MaterialApp(home: AddUserView()),
        ),
      );

      final field = find.byType(TextFormField).at(1);
      await tester.enterText(field, '12a34567');
      expect(tester.widget<TextFormField>(field).controller!.text, '1234567');

      await tester.tap(find.text('Save User'));
      await tester.pump();

      expect(find.text(IndianMobileValidator.message), findsOneWidget);
    },
  );

  testWidgets(
    'home shows exactly one footer loading spinner while loading more',
    (tester) async {
      final viewModel = _StaticUserViewModel()
        ..isLoadingMore = true
        ..hasMore = true;

      await tester.pumpWidget(
        ChangeNotifierProvider<UserViewModel>.value(
          value: viewModel,
          child: const MaterialApp(home: HomeView()),
        ),
      );
      await tester.pump();

      expect(find.text('Ananya Sharma'), findsOneWidget);
      expect(find.text('+91 98765 43210'), findsOneWidget);
      expect(find.text('Age 34'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Loading more users...'), findsNothing);
    },
  );

  testWidgets('user cards display actual age values and null fallback', (
    tester,
  ) async {
    final viewModel = _StaticUserViewModel()
      ..users.addAll([
        UserModel(
          id: 2,
          name: 'Ramesh Patel',
          phoneNumber: '9876543211',
          age: 67,
        ),
        UserModel(
          id: 3,
          name: 'Unknown Age',
          phoneNumber: '9876543212',
          age: null,
        ),
      ]);

    await tester.pumpWidget(
      ChangeNotifierProvider<UserViewModel>.value(
        value: viewModel,
        child: const MaterialApp(home: HomeView()),
      ),
    );
    await tester.pump();

    expect(find.text('Age 34'), findsOneWidget);
    expect(find.text('Age 67'), findsOneWidget);
    expect(find.text('Age N/A'), findsOneWidget);
    expect(find.text('Age null'), findsNothing);
    expect(find.text('Younger'), findsOneWidget);
    expect(find.text('Older'), findsOneWidget);
  });

  testWidgets(
    'fast responses show one indicator for at least 4 seconds on three pages',
    (tester) async {
      final loadingPages = <int>[];
      final service = _MultiPageUserService(
        totalPages: 4,
        onFetch: (page) {
          if (page > 1) loadingPages.add(page);
        },
      );
      final viewModel = UserViewModel(
        service,
        minimumLoadingMoreDuration: _minimumLoadingMoreDuration,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<UserViewModel>.value(
          value: viewModel,
          child: const MaterialApp(home: HomeView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(service.fetchCount, 1);
      expect(viewModel.users.length, 10);

      for (var page = 2; page <= 4; page++) {
        await _scrollNearBottom(tester);
        await tester.pump();

        expect(service.fetchCount, page);
        expect(service.requestedPages.last, page);
        expect(loadingPages, contains(page));
        expect(viewModel.isLoadingMore, isTrue);
        expect(find.byType(CircularProgressIndicator), findsWidgets);
        expect(find.text('Loading more users...'), findsNothing);

        await tester.pump(const Duration(seconds: 3));
        expect(viewModel.isLoadingMore, isTrue);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(viewModel.users.length, page * 10);

        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(viewModel.isLoadingMore, isFalse);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Loading more users...'), findsNothing);
        expect(viewModel.users.length, page * 10);
        expect(viewModel.hasMore, page < 4);
      }

      await _scrollNearBottom(tester);
      await tester.pump(const Duration(milliseconds: 100));

      expect(service.fetchCount, 4);
      expect(viewModel.hasMore, isFalse);
      expect(viewModel.isLoadingMore, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Loading more users...'), findsNothing);
    },
  );

  testWidgets(
    'slow responses show the indicator on every page and prevent duplicates',
    (tester) async {
      final service = _MultiPageUserService(totalPages: 4, gated: true);
      final viewModel = UserViewModel(
        service,
        minimumLoadingMoreDuration: _minimumLoadingMoreDuration,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<UserViewModel>.value(
          value: viewModel,
          child: const MaterialApp(home: HomeView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(service.fetchCount, 1);
      expect(viewModel.users.length, 10);

      for (var page = 2; page <= 4; page++) {
        await _scrollNearBottom(tester);

        expect(service.fetchCount, page);
        expect(service.pending.length, 1);
        expect(viewModel.isLoadingMore, isTrue);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Loading more users...'), findsNothing);

        await tester.pump(const Duration(seconds: 5));
        expect(viewModel.isLoadingMore, isTrue);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        await _scrollNearBottom(tester);
        expect(service.fetchCount, page);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        service.completeNext();
        await tester.pump();
        await tester.pumpAndSettle();

        expect(viewModel.isLoadingMore, isFalse);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Loading more users...'), findsNothing);
        expect(viewModel.users.length, page * 10);
        expect(viewModel.hasMore, page < 4);
      }

      await _scrollNearBottom(tester);
      await tester.pump(const Duration(milliseconds: 100));

      expect(service.fetchCount, 4);
      expect(viewModel.hasMore, isFalse);
      expect(viewModel.isLoadingMore, isFalse);
      expect(find.text('Loading more users...'), findsNothing);
      expect(viewModel.users.map((user) => user.id).toSet().length, 40);
    },
  );
}
