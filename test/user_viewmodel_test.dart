import 'package:flutter_test/flutter_test.dart';

import 'package:totalx_software/core/network/api_client.dart';
import 'package:totalx_software/models/user_model.dart';
import 'package:totalx_software/services/user_service.dart';
import 'package:totalx_software/viewmodels/user_viewmodel.dart';

class FakeUserService extends UserService {
  FakeUserService() : super(ApiClient());

  final List<UserModel> users = [];
  bool shouldFail = false;
  bool apiHasMore = true;
  bool includeDuplicateOnSecondPage = false;
  int fetchCount = 0;
  int? lastPage;
  String? lastSearch;
  String? lastAgeCategory;

  @override
  Future<UserPage> fetchUsers({
    required int page,
    required int limit,
    String search = '',
    String? ageCategory,
  }) async {
    fetchCount++;
    lastPage = page;
    lastSearch = search;
    lastAgeCategory = ageCategory;

    if (shouldFail) {
      throw Exception('Unable to load users.');
    }

    final start = (page - 1) * limit;
    var pageUsers = users.skip(start).take(limit).toList();
    if (page == 2 && includeDuplicateOnSecondPage && pageUsers.isNotEmpty) {
      pageUsers = [users.first, ...pageUsers];
    }

    final hasMore = apiHasMore && start + limit < users.length;
    return UserPage(
      users: pageUsers,
      hasMore: hasMore,
      nextPage: hasMore ? page + 1 : null,
      total: users.length,
    );
  }
}

UserModel _user(int id) {
  return UserModel(
    id: id,
    name: 'User $id',
    phoneNumber: '98765432${id.toString().padLeft(2, '0')}',
    age: id % 70,
  );
}

void main() {
  test('refresh and loadUsers paginate users', () async {
    final service = FakeUserService();
    service.users.addAll(List.generate(12, (index) => _user(index + 1)));
    final viewModel = UserViewModel(service, minimumLoadingMoreDuration: Duration.zero);

    await viewModel.refresh();

    expect(viewModel.users.length, 10);
    expect(viewModel.hasMore, isTrue);
    expect(service.lastPage, 1);
    expect(viewModel.errorMessage, isNull);

    await viewModel.loadUsers();

    expect(viewModel.users.length, 12);
    expect(viewModel.hasMore, isFalse);
    expect(service.lastPage, 2);
    expect(service.fetchCount, 2);
  });

  test('lazy loads all users across more than 20 records', () async {
    final service = FakeUserService();
    service.users.addAll(List.generate(24, (index) => _user(index + 1)));
    final viewModel = UserViewModel(service, minimumLoadingMoreDuration: Duration.zero);

    await viewModel.refresh();
    expect(viewModel.users.length, 10);
    expect(viewModel.isLoadingMore, isFalse);

    await viewModel.loadUsers();
    await viewModel.loadUsers();

    expect(viewModel.users.length, 24);
    expect(viewModel.users.map((user) => user.id).toSet().length, 24);
    expect(viewModel.hasMore, isFalse);
    expect(service.fetchCount, 3);
  });

  test('API has_more stops pagination even when a page is full', () async {
    final service = FakeUserService();
    service.users.addAll(List.generate(20, (index) => _user(index + 1)));
    service.apiHasMore = false;
    final viewModel = UserViewModel(service, minimumLoadingMoreDuration: Duration.zero);

    await viewModel.refresh();

    expect(viewModel.users.length, 10);
    expect(viewModel.hasMore, isFalse);
    expect(service.fetchCount, 1);
  });

  test('duplicate API users are ignored and duplicate requests are blocked',
      () async {
    final service = FakeUserService();
    service.users.addAll(List.generate(20, (index) => _user(index + 1)));
    service.includeDuplicateOnSecondPage = true;
    final viewModel = UserViewModel(service, minimumLoadingMoreDuration: Duration.zero);

    await viewModel.refresh();

    final firstLoad = viewModel.loadUsers();
    final duplicateRequest = viewModel.loadUsers();
    expect(viewModel.isLoadingMore, isTrue);
    await firstLoad;
    await duplicateRequest;

    expect(service.fetchCount, 2);
    expect(viewModel.users.length, 20);
    expect(viewModel.users.map((user) => user.id).toSet().length, 20);
    expect(viewModel.isLoadingMore, isFalse);
  });

  test('search and age filters reset pagination and can be cleared', () async {
    final service = FakeUserService();
    service.users.add(_user(1));
    final viewModel = UserViewModel(service, minimumLoadingMoreDuration: Duration.zero);

    viewModel.searchQuery = 'Rahul';
    viewModel.setAgeCategory('older');

    expect(service.lastPage, 1);
    expect(service.lastSearch, 'Rahul');
    expect(service.lastAgeCategory, 'older');
    expect(viewModel.searchQuery, 'Rahul');
    expect(viewModel.ageCategory, 'older');

    viewModel.clearFilters();

    expect(viewModel.searchQuery, '');
    expect(viewModel.ageCategory, isNull);
    expect(service.lastPage, 1);
    expect(service.lastSearch, '');
    expect(service.lastAgeCategory, isNull);
  });

  test('error state is shown and cleared after a successful retry', () async {
    final service = FakeUserService();
    service.shouldFail = true;
    final viewModel = UserViewModel(service, minimumLoadingMoreDuration: Duration.zero);

    await viewModel.refresh();

    expect(viewModel.users, isEmpty);
    expect(viewModel.errorMessage, 'Unable to load users.');

    service.shouldFail = false;
    await viewModel.refresh();

    expect(viewModel.errorMessage, isNull);
    expect(viewModel.isLoading, isFalse);
  });

  test('model uses saved API values and formats phone numbers', () {
    final user = UserModel.fromJson({
      'id': 7,
      'name': 'Ananya Sharma',
      'phone_number': '9876543210',
      'age': 34,
      'image_path': '/uploads/example.png',
    });

    expect(user.name, 'Ananya Sharma');
    expect(user.phoneNumber, '9876543210');
    expect(user.formattedPhoneNumber, '+91 98765 43210');
  });
}
