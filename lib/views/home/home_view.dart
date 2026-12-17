import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_config.dart';
import '../../models/user_model.dart';
import '../../viewmodels/user_viewmodel.dart';
import 'add_user_view.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final vm = context.read<UserViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) => vm.refresh());
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      context.read<UserViewModel>().loadUsers();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _ageLabel(int age) {
    if (age > 60) return 'Older';
    if (age < 60) return 'Younger';
    return 'Age 60';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Users',
          style: TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.w700),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF2563EB),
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
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: context.read<UserViewModel>().setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Search by name or phone number',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Consumer<UserViewModel>(
              builder: (context, vm, _) {
                return Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: vm.ageCategory == null,
                      onSelected: (_) => vm.setAgeCategory(null),
                    ),
                    ChoiceChip(
                      label: const Text('Older (above 60)'),
                      selected: vm.ageCategory == 'older',
                      onSelected: (_) => vm.setAgeCategory('older'),
                    ),
                    ChoiceChip(
                      label: const Text('Younger (below 60)'),
                      selected: vm.ageCategory == 'younger',
                      onSelected: (_) => vm.setAgeCategory('younger'),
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
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(vm.errorMessage!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: vm.refresh,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (vm.users.isEmpty) {
                  return const Center(child: Text('No users found.'));
                }

                return RefreshIndicator(
                  onRefresh: vm.refresh,
                  child: ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: vm.users.length + (vm.isLoadingMore ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index >= vm.users.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final user = vm.users[index];
                      return _UserTile(user: user, ageLabel: _ageLabel(user.age));
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final UserModel user;
  final String ageLabel;

  const _UserTile({required this.user, required this.ageLabel});

  @override
  Widget build(BuildContext context) {
    final imageUrl = ApiConfig.imageUrl(user.imagePath);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: const Color(0xFFE8F0FE),
            backgroundImage: imageUrl != null ? CachedNetworkImageProvider(imageUrl) : null,
            child: imageUrl == null
                ? const Icon(Icons.person, color: Color(0xFF2563EB))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '+91 ${user.phoneNumber}',
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 2),
                Text(
                  'Age: ${user.age} ($ageLabel)',
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
