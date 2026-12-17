import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/user_service.dart';

class UserViewModel extends ChangeNotifier {
  final UserService _userService;

  UserViewModel(this._userService);

  final List<UserModel> users = [];
  bool isLoading = false;
  bool isLoadingMore = false;
  bool hasMore = true;
  String? errorMessage;
  String searchQuery = '';
  String? ageCategory;
  int _page = 1;
  final int _limit = 10;
  Timer? _searchDebounce;
  int _requestId = 0;

  Future<void> loadUsers({bool refresh = false}) async {
    if (isLoading || isLoadingMore) return;
    if (!refresh && !hasMore) return;

    final requestId = ++_requestId;
    final nextPage = refresh ? 1 : _page;

    if (refresh) {
      isLoading = true;
      errorMessage = null;
    } else {
      isLoadingMore = true;
    }
    notifyListeners();

    try {
      final result = await _userService.fetchUsers(
        page: nextPage,
        limit: _limit,
        search: searchQuery,
        ageCategory: ageCategory,
      );

      if (requestId != _requestId) return;

      if (refresh) {
        users.clear();
      }
      users.addAll(result);
      _page = nextPage + 1;
      hasMore = result.length == _limit;
      errorMessage = null;
    } catch (error) {
      if (requestId != _requestId) return;
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      if (refresh) {
        users.clear();
      }
    } finally {
      if (requestId == _requestId) {
        isLoading = false;
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() => loadUsers(refresh: true);

  void setSearchQuery(String value) {
    _searchDebounce?.cancel();
    searchQuery = value.trim();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      _page = 1;
      hasMore = true;
      loadUsers(refresh: true);
    });
  }

  void setAgeCategory(String? value) {
    ageCategory = value;
    _page = 1;
    hasMore = true;
    loadUsers(refresh: true);
  }

  Future<String?> addUser({
    required String name,
    required String phoneNumber,
    required int age,
    File? image,
  }) async {
    try {
      await _userService.createUser(
        name: name,
        phoneNumber: phoneNumber,
        age: age,
        image: image,
      );
      return null;
    } catch (error) {
      return error.toString().replaceFirst('Exception: ', '');
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }
}
