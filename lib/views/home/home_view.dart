import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/user_model.dart';
import '../../viewmodels/user_viewmodel.dart';
import '../../widgets/app_error_banner.dart';
import 'add_user_view.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final UserViewModel _viewModel;
  static const double _loadMoreTriggerExtent = 300;

  @override
  void initState() {
    super.initState();
    _viewModel = context.read<UserViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.refresh());
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.extentAfter <= _loadMoreTriggerExtent) {
      _loadMoreIfNeeded();
    }
  }

  void _loadMoreIfNeeded() {
    if (_viewModel.users.isEmpty ||
        _viewModel.isLoading ||
        _viewModel.isLoadingMore ||
        !_viewModel.hasMore ||
        _viewModel.errorMessage != null) {
      return;
    }
    _viewModel.loadUsers();
  }

  void _checkViewportAfterBuild() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.maxScrollExtent <= 0 ||
          position.extentAfter <= _loadMoreTriggerExtent) {
        _loadMoreIfNeeded();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    context.read<UserViewModel>().clearFilters();
  }

  bool _hasActiveFilters(UserViewModel vm) {
    return vm.searchQuery.isNotEmpty || vm.ageCategory != null;
  }

  String? _ageLabel(int? age) {
    if (age == null) return null;
    if (age > 60) return 'Older';
    if (age < 60) return 'Younger';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Users'),
        actions: [
          IconButton(
            tooltip: 'Refresh users',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => context.read<UserViewModel>().refresh(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () async {
          final navigator = Navigator.of(context);
          final userViewModel = context.read<UserViewModel>();
          final added = await navigator.push<bool>(
            MaterialPageRoute(builder: (_) => const AddUserView()),
          );
          if (added == true && mounted) {
            userViewModel.refresh();
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Add User'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Consumer<UserViewModel>(
              builder: (context, vm, _) {
                final isSearching = vm.isLoading && vm.searchQuery.isNotEmpty;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    controller: _searchController,
                    onChanged: vm.setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Search by name or phone number',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: _clearFilters,
                            )
                          : null,
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Consumer<UserViewModel>(
                builder: (context, vm, _) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AGE GROUP',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: vm.ageCategory == null,
                            onSelected: (_) => vm.setAgeCategory(null),
                          ),
                          ChoiceChip(
                            label: const Text('Older (> 60)'),
                            selected: vm.ageCategory == 'older',
                            onSelected: (_) => vm.setAgeCategory('older'),
                          ),
                          ChoiceChip(
                            label: const Text('Younger (< 60)'),
                            selected: vm.ageCategory == 'younger',
                            onSelected: (_) => vm.setAgeCategory('younger'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Consumer<UserViewModel>(
                builder: (context, vm, _) {
                  if (vm.isLoading && vm.users.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (vm.errorMessage != null && vm.users.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: vm.refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 120),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: AppErrorBanner(
                              message: vm.errorMessage!,
                              onRetry: vm.refresh,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  if (vm.users.isEmpty) {
                    return RefreshIndicator(
                      onRefresh: vm.refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 120),
                          _EmptyStateView(
                            hasFilters: _hasActiveFilters(vm),
                            onClear: _clearFilters,
                          ),
                        ],
                      ),
                    );
                  }

                  if (vm.users.isNotEmpty &&
                      vm.hasMore &&
                      !vm.isLoadingMore &&
                      vm.errorMessage == null) {
                    _checkViewportAfterBuild();
                  }

                  return RefreshIndicator(
                    onRefresh: vm.refresh,
                    child: Column(
                      children: [
                        if (vm.errorMessage != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: AppErrorBanner(
                              message: vm.errorMessage!,
                              onRetry: () => vm.loadUsers(),
                            ),
                          ),
                        Expanded(
                          child: ListView.separated(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                            itemCount: vm.users.length + 1,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              if (index >= vm.users.length) {
                                if (vm.isLoadingMore) {
                                  return const SizedBox(height: 24);
                                }

                                if (!vm.hasMore) {
                                  return const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 16),
                                    child: Center(
                                      child: Text(
                                        'You have reached the end.',
                                        style: TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                return const SizedBox(height: 24);
                              }

                              final user = vm.users[index];
                              return _UserTile(
                                user: user,
                                ageLabel: _ageLabel(user.age),
                              );
                            },
                          ),
                        ),
                        if (vm.isLoadingMore)
                          const Padding(
                            padding: EdgeInsets.only(top: 4, bottom: 20),
                            child: Center(
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final UserModel user;
  final String? ageLabel;

  const _UserTile({required this.user, required this.ageLabel});

  @override
  Widget build(BuildContext context) {
    final imageUrl = ApiConfig.imageUrl(user.imagePath);
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipOval(
              child: Container(
                width: 56,
                height: 56,
                color: AppColors.primarySoft,
                child: imageUrl != null
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => const Icon(
                          Icons.person_rounded,
                          color: AppColors.primary,
                          size: 30,
                        ),
                        placeholder: (_, _) => const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.person_rounded,
                        color: AppColors.primary,
                        size: 30,
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      if (ageLabel != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            ageLabel!,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.phone_outlined,
                        size: 16,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          user.formattedPhoneNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Age ${user.ageText}',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyStateView extends StatelessWidget {
  final bool hasFilters;
  final VoidCallback onClear;

  const _EmptyStateView({required this.hasFilters, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.people_outline_rounded,
              size: 56,
              color: AppColors.primary,
            ),
            const SizedBox(height: 16),
            const Text(
              'No users found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasFilters
                  ? 'Try a different search or age group.'
                  : 'Add your first user to get started.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            if (hasFilters) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onClear,
                child: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
