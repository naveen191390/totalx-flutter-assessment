import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/user_service.dart';

class UserViewModel extends ChangeNotifier {
  final UserService _userService;
  final Duration minimumLoadingMoreDuration;
  final DateTime Function() _now;

  UserViewModel(
    this._userService, {
    this.minimumLoadingMoreDuration = const Duration(seconds: 4),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final List<UserModel> users = [];
  bool isLoading = false;
  bool isLoadingMore = false;
  bool hasMore = true;
  String? errorMessage;
  String searchQuery = '';
  String? ageCategory;
  int _nextPage = 1;
  static const int _limit = 10;
  Timer? _searchDebounce;
  int _requestId = 0;

  Future<void> loadUsers({bool refresh = false}) async {
    if (!refresh && (isLoading || isLoadingMore)) return;
    if (!refresh && !hasMore) return;

    final requestId = ++_requestId;
    final nextPage = refresh ? 1 : (_nextPage > 0 ? _nextPage : 1);

    isLoading = refresh;
    isLoadingMore = !refresh;
    errorMessage = null;
    notifyListeners();

    final startedAt = _now();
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

      final existingIds = users.map((user) => user.id).toSet();
      final newUsers = result.users.where(
        (user) => !existingIds.contains(user.id),
      );
      users.addAll(newUsers);

      _nextPage = result.nextPage ?? nextPage + 1;
      hasMore = result.hasMore;
      errorMessage = null;
    } catch (error) {
      if (requestId != _requestId) return;
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      if (refresh) {
        users.clear();
        _nextPage = 1;
        hasMore = true;
      }
    } finally {
      if (requestId == _requestId) {
        if (!refresh) {
          final elapsed = _now().difference(startedAt);
          final remaining = minimumLoadingMoreDuration - elapsed;
          if (remaining > Duration.zero) {
            await Future.delayed(remaining);
          }
        }
        if (requestId == _requestId) {
          isLoading = false;
          isLoadingMore = false;
          notifyListeners();
        }
      }
    }
  }

  Future<void> refresh() async {
    _searchDebounce?.cancel();
    _nextPage = 1;
    hasMore = true;
    await loadUsers(refresh: true);
  }

  void clearFilters() {
    _searchDebounce?.cancel();
    _requestId++;
    searchQuery = '';
    ageCategory = null;
    _nextPage = 1;
    hasMore = true;
    errorMessage = null;
    isLoading = false;
    isLoadingMore = false;
    notifyListeners();
    loadUsers(refresh: true);
  }

  void setSearchQuery(String value) {
    _searchDebounce?.cancel();
    searchQuery = value.trim();
    _requestId++;
    _nextPage = 1;
    hasMore = true;
    errorMessage = null;
    isLoading = false;
    isLoadingMore = false;
    notifyListeners();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      loadUsers(refresh: true);
    });
  }

  void setAgeCategory(String? value) {
    if (ageCategory == value) return;
    _searchDebounce?.cancel();
    _requestId++;
    ageCategory = value;
    _nextPage = 1;
    hasMore = true;
    errorMessage = null;
    isLoading = false;
    isLoadingMore = false;
    notifyListeners();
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
