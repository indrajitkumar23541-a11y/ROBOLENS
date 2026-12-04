import 'package:flutter/material.dart';
import 'core/networking/api_client.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/robolens_widgets.dart';
import 'features/authentication/screens/create_pin_screen.dart';
import 'features/authentication/screens/lets_you_in_screen.dart';
import 'features/feed/models/reel_model.dart';
import 'features/feed/screens/vertical_feed_screen.dart';
import 'features/onboarding/screens/choose_interest_screen.dart';
import 'features/onboarding/screens/fill_profile_screen.dart';
import 'features/onboarding/screens/onboarding_screen.dart';
import 'features/onboarding/screens/splash_screen.dart';
import 'features/recording/screens/camera_recording_screen.dart';
import 'features/submissions/models/submission_model.dart';
import 'features/task_discovery/models/task_model.dart';
import 'features/task_instructions/screens/task_detail_screen.dart';

void main() {
  runApp(const RoboLensApp());
}

class RoboLensApp extends StatelessWidget {
  const RoboLensApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ROBOLENS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const SplashScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  void _openQuickCapture() {
    final defaultTask = TaskModel(
      id: 'task_cup_manipulation_v1',
      title: 'Tabletop Cup Pick & Place',
      category: 'tabletop_manipulation',
      description: 'Pick cup from table, rotate 90°, and place gently into tray.',
      instructionsMd: 'Frame 30° from above. Grasp firmly.',
      expectedDurationMin: 8,
      expectedDurationMax: 35,
      rewardAmount: 150,
      status: 'ACTIVE',
      version: 1,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CameraRecordingScreen(task: defaultTask),
      ),
    );
  }

  Future<void> _handleLogout() async {
    await ApiClient().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LetsYouInScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = ResponsiveFrame.isTablet(context);

    final screens = [
      const VerticalFeedScreen(),
      const TaskDiscoveryScreen(),
      const SizedBox.shrink(),
      const SubmissionsListScreen(),
      ProfileScreen(onLogout: _handleLogout),
    ];

    if (isTablet) {
      return Scaffold(
        backgroundColor: RoboColors.bgCanvas,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _currentIndex == 2 ? 0 : _currentIndex,
              onDestinationSelected: (idx) {
                if (idx == 2) {
                  _openQuickCapture();
                } else {
                  setState(() => _currentIndex = idx);
                }
              },
              backgroundColor: RoboColors.bgSurface,
              indicatorColor: RoboColors.coralSoft,
              selectedIconTheme: const IconThemeData(color: RoboColors.coral),
              unselectedIconTheme: const IconThemeData(color: RoboColors.textMuted),
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore_rounded),
                  label: Text('Tasks'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.add_box_rounded, color: RoboColors.coral),
                  label: Text('Record'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.inbox_outlined),
                  selectedIcon: Icon(Icons.inbox_rounded),
                  label: Text('Uploads'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: Text('Profile'),
                ),
              ],
            ),
            const VerticalDivider(width: 1, color: RoboColors.borderSubtle),
            Expanded(child: screens[_currentIndex]),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      body: screens[_currentIndex],
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: RoboColors.bgCanvas,
          border: Border(top: BorderSide(color: RoboColors.borderSubtle)),
        ),
        child: SafeArea(
          child: SizedBox(
            height: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _bottomTab(0, 'assets/nav_home.png', 'Home'),
                _bottomTab(1, 'assets/nav_discover.png', 'Discover'),
                GestureDetector(
                  onTap: _openQuickCapture,
                  child: Container(
                    width: 48,
                    height: 34,
                    decoration: BoxDecoration(
                      color: RoboColors.coral,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: RoboColors.coral.withOpacity(0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
                  ),
                ),
                _bottomTab(3, 'assets/nav_inbox.png', 'Inbox'),
                _bottomTab(4, 'assets/nav_profile.png', 'Profile'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomTab(int idx, String assetPath, String label) {
    final active = _currentIndex == idx;
    return InkWell(
      onTap: () => setState(() => _currentIndex = idx),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: RoboColors.coral.withOpacity(0.35),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              ),
              child: Opacity(
                opacity: active ? 1.0 : 0.72,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Image.asset(
                    assetPath,
                    width: 24,
                    height: 24,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? RoboColors.coral : RoboColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. Task Discovery Screen (Filtered by Interests + Live Backend)
// ---------------------------------------------------------------------------
class TaskDiscoveryScreen extends StatefulWidget {
  const TaskDiscoveryScreen({super.key});

  @override
  State<TaskDiscoveryScreen> createState() => _TaskDiscoveryScreenState();
}

class _TaskDiscoveryScreenState extends State<TaskDiscoveryScreen> {
  final _apiClient = ApiClient();
  final TextEditingController _searchCtrl = TextEditingController();
  List<TaskModel> _tasks = [];
  List<String> _interests = [];
  String _selectedCat = 'ALL';
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    setState(() => _isLoading = true);
    final interests = await TokenStorage.getInterests();
    final res = await _apiClient.getTasks();
    if (!mounted) return;
    setState(() {
      _interests = interests;
      _isLoading = false;
      if (res.success && res.data != null && res.data!.isNotEmpty) {
        _tasks = res.data!;
      } else {
        _tasks = _getFallbackTasks();
      }
    });
  }

  List<TaskModel> _getFallbackTasks() {
    return [
      TaskModel(
        id: 'task_cup_manipulation_v1',
        title: 'Tabletop Cup Pick & Place',
        category: 'tabletop_manipulation',
        description: 'Pick cup from table, rotate 90°, and place into marked tray.',
        instructionsMd: 'Position camera angled 30° from above. Reach and grasp cup firmly.',
        expectedDurationMin: 8,
        expectedDurationMax: 35,
        rewardAmount: 150.0,
        status: 'ACTIVE',
        version: 1,
      ),
      TaskModel(
        id: 'task_drawer_storage_v1',
        title: 'Cabinet Drawer Pull & Storage',
        category: 'household_manipulation',
        description: 'Grasp handle, pull drawer open, place item inside, and close.',
        instructionsMd: 'Ensure drawer face and interior are visible.',
        expectedDurationMin: 10,
        expectedDurationMax: 45,
        rewardAmount: 200.0,
        status: 'ACTIVE',
        version: 1,
      ),
      TaskModel(
        id: 'task_peg_alignment_v1',
        title: 'Peg-in-Hole Precision Alignment',
        category: 'precision_assembly',
        description: 'Pick peg and insert vertically into receptacle hole with precision.',
        instructionsMd: 'Close-up camera framing on receptacle opening.',
        expectedDurationMin: 12,
        expectedDurationMax: 60,
        rewardAmount: 280.0,
        status: 'ACTIVE',
        version: 1,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final categories = ['ALL', ...{for (final t in _tasks) t.category}];
    final filtered = _tasks.where((t) {
      if (_selectedCat != 'ALL' && t.category != _selectedCat) return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        return t.title.toLowerCase().contains(q) ||
            t.category.toLowerCase().contains(q) ||
            t.description.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final grouped = <String, List<TaskModel>>{};
    for (final t in filtered) {
      grouped.putIfAbsent(t.category, () => []).add(t);
    }

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      body: SafeArea(
        child: ResponsiveFrame(
          tabletMaxWidth: 780,
          child: RefreshIndicator(
            onRefresh: _loadTasks,
            color: RoboColors.coral,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                // Search Header Row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: RoboColors.bgSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RoboColors.borderSubtle),
                        ),
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _searchQuery = v),
                          style: const TextStyle(fontSize: 14),
                          decoration: InputDecoration(
                            hintText: 'Search robotics reels & tasks...',
                            hintStyle: const TextStyle(color: RoboColors.textMuted, fontSize: 13.5),
                            prefixIcon: const Icon(Icons.search_rounded, color: RoboColors.textMuted, size: 20),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded, size: 18, color: RoboColors.textMuted),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _loadTasks,
                      icon: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white),
                      tooltip: 'Refresh Discover',
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Category Filter Pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: categories.map((cat) {
                      final active = _selectedCat == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedCat = cat),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: active ? RoboColors.coral : RoboColors.bgSurface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: active ? RoboColors.coral : RoboColors.borderSubtle,
                              ),
                            ),
                            child: Text(
                              cat == 'ALL' ? 'ALL' : '#${cat.toUpperCase().replaceAll('_', ' ')}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : RoboColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 18),

                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CoralDottedSpinner()),
                  )
                else if (grouped.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        'No matching motion categories.',
                        style: TextStyle(color: RoboColors.textMuted),
                      ),
                    ),
                  )
                else
                  ...grouped.entries.map((entry) {
                    final cat = entry.key;
                    final list = entry.value;
                    final isPref = _interests.any((i) => i.toLowerCase().contains(cat.split('_').first));
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Grouped #category Header Row
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: RoboColors.bgSurface,
                                  border: Border.all(color: RoboColors.borderSubtle),
                                ),
                                alignment: Alignment.center,
                                child: const Text(
                                  '#',
                                  style: TextStyle(
                                    color: RoboColors.coral,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.replaceAll('_', '_'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    Text(
                                      isPref ? 'Recommended domain' : 'Trending robotics hashtag',
                                      style: const TextStyle(
                                        color: RoboColors.textMuted,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: RoboColors.bgSurface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: RoboColors.borderSubtle),
                                ),
                                child: Text(
                                  '${list.length * 140}M views ›',
                                  style: const TextStyle(
                                    color: RoboColors.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // 3-Column Horizontal Motion Strip
                          SizedBox(
                            height: 152,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: list.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final task = list[idx];
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => TaskDetailScreen(task: task),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    width: 114,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          RoboColors.bgSurface,
                                          idx.isEven
                                              ? RoboColors.coral.withOpacity(0.18)
                                              : RoboColors.emerald.withOpacity(0.16),
                                        ],
                                      ),
                                      border: Border.all(color: RoboColors.borderSubtle),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: RoboColors.coral,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '₹${task.rewardAmount.toInt()}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            const Icon(
                                              Icons.play_arrow_rounded,
                                              color: Colors.white70,
                                              size: 16,
                                            ),
                                          ],
                                        ),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              task.title,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${task.expectedDurationMin}-${task.expectedDurationMax}s',
                                              style: const TextStyle(
                                                color: RoboColors.textMuted,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Submissions Inbox Screen
// ---------------------------------------------------------------------------
class SubmissionsListScreen extends StatefulWidget {
  const SubmissionsListScreen({super.key});

  @override
  State<SubmissionsListScreen> createState() => _SubmissionsListScreenState();
}

class _SubmissionsListScreenState extends State<SubmissionsListScreen> {
  final _apiClient = ApiClient();
  List<SubmissionModel> _submissions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSubmissions();
  }

  Future<void> _loadSubmissions() async {
    setState(() => _isLoading = true);
    final res = await _apiClient.getMySubmissions();
    if (mounted) {
      setState(() {
        _isLoading = false;
        if (res.success && res.data != null) {
          _submissions = res.data!;
        }
      });
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'APPROVED':
        return RoboColors.emerald;
      case 'PROCESSING':
        return RoboColors.coral;
      case 'IN_REVIEW':
        return RoboColors.amber;
      case 'REJECTED':
      case 'FAILED':
        return Colors.redAccent;
      default:
        return RoboColors.textMuted;
    }
  }

  String _shortEpisodeId(String id) => id.length > 8 ? id.substring(0, 8) : id;

  Future<void> _inspectSubmission(SubmissionModel s) async {
    final annRes = await _apiClient.getSubmissionAnnotations(s.id);
    if (!mounted) return;
    final annos = annRes.data ?? [];

    showModalBottomSheet(
      context: context,
      backgroundColor: RoboColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Episode ${_shortEpisodeId(s.episodeId)} · ${s.status}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text('Task ID: ${s.taskId}', style: const TextStyle(color: RoboColors.textMuted, fontSize: 12.5)),
            const Divider(height: 22, color: RoboColors.borderSubtle),
            if (annos.isEmpty)
              const Text(
                'No AI or human action segments generated yet.',
                style: TextStyle(color: RoboColors.textSecondary, fontSize: 13),
              )
            else
              ...annos.take(5).map((a) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${a['label']} (${a['start_time_ms']}–${a['end_time_ms']}ms)',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          a['source'] ?? 'AI_GENERATED',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: a['source'] == 'HUMAN_VERIFIED'
                                ? RoboColors.emerald
                                : RoboColors.coralBright,
                          ),
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  String _filterMode = 'All';

  @override
  Widget build(BuildContext context) {
    final visible = _submissions.where((s) {
      if (_filterMode == 'Approved') return s.status.toUpperCase() == 'APPROVED';
      if (_filterMode == 'In Review') {
        return s.status.toUpperCase() == 'IN_REVIEW' || s.status.toUpperCase() == 'PROCESSING';
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        centerTitle: true,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('All activity', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down_rounded, size: 20),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadSubmissions),
        ],
      ),
      body: ResponsiveFrame(
        tabletMaxWidth: 780,
        child: RefreshIndicator(
          onRefresh: _loadSubmissions,
          color: RoboColors.coral,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(
                  children: ['All', 'Approved', 'In Review'].map((mode) {
                    final active = _filterMode == mode;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _filterMode = mode),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: active ? RoboColors.coral : RoboColors.bgSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: active ? RoboColors.coral : RoboColors.borderSubtle,
                            ),
                          ),
                          child: Text(
                            mode,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : RoboColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CoralDottedSpinner())
                    : visible.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.notifications_none_rounded, size: 60, color: Colors.white24),
                                  SizedBox(height: 12),
                                  Text(
                                    'No activity or submissions yet.',
                                    style: TextStyle(color: RoboColors.textSecondary, fontSize: 15),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Tap + below to record or upload a robotics demo.',
                                    style: TextStyle(color: RoboColors.textMuted, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            itemCount: visible.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final s = visible[index];
                              final color = _getStatusColor(s.status);
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _inspectSubmission(s),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 23,
                                        backgroundColor: color.withOpacity(0.16),
                                        child: Icon(
                                          s.status.toUpperCase() == 'APPROVED'
                                              ? Icons.verified_rounded
                                              : Icons.precision_manufacturing_rounded,
                                          color: color,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Episode ${_shortEpisodeId(s.episodeId)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${s.status} · Task ${s.taskId}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: RoboColors.textMuted,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      ElevatedButton(
                                        onPressed: () => _inspectSubmission(s),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: RoboColors.coral,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                          minimumSize: const Size(78, 32),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                        ),
                                        child: const Text(
                                          'View',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Contributor Profile & Security Settings Screen
// ---------------------------------------------------------------------------
class ProfileScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const ProfileScreen({super.key, required this.onLogout});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _apiClient = ApiClient();
  String _name = 'Verified Contributor';
  String _email = '';
  String _role = 'CONTRIBUTOR';
  List<String> _interests = [];
  List<ReelModel> _reels = [];
  bool _hasPin = false;
  int _subTab = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final res = await _apiClient.getProfile();
    final reelsRes = await _apiClient.getReelsFeed(tab: 'for_you');
    final interests = await TokenStorage.getInterests();
    final pin = await TokenStorage.getPin();
    if (!mounted) return;
    setState(() {
      _interests = interests;
      _hasPin = pin != null && pin.isNotEmpty;
      if (reelsRes.success && reelsRes.data != null) {
        _reels = reelsRes.data!;
      }
      if (res.success && res.data != null) {
        _name = res.data!['full_name'] ?? _name;
        _email = res.data!['email'] ?? '';
        _role = res.data!['role'] ?? 'CONTRIBUTOR';
      }
    });
  }

  void _openSettingsScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPrivacyScreen(
          email: _email,
          interestsCount: _interests.length,
          hasPin: _hasPin,
          onProfileUpdated: _loadProfile,
          onLogout: widget.onLogout,
        ),
      ),
    );
  }

  void _openQuickUpload() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CameraRecordingScreen(
          task: TaskModel(
            id: 'task_cup_manipulation_v1',
            title: 'Tabletop Motion Demo',
            category: 'tabletop_manipulation',
            description: 'Record a motion demonstration for Physical AI training.',
            instructionsMd: 'Keep hands and objects clearly framed.',
            expectedDurationMin: 5,
            expectedDurationMax: 60,
            rewardAmount: 150,
            status: 'ACTIVE',
            version: 1,
          ),
        ),
      ),
    );
  }

  Widget _statCol(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: RoboColors.textMuted, fontSize: 11.5)),
        ],
      ),
    );
  }

  Widget _subTabButton(int index, IconData icon) {
    final active = _subTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _subTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? Colors.white : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Icon(
            icon,
            color: active ? Colors.white : RoboColors.textMuted,
            size: 22,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = _name.isNotEmpty ? _name[0].toUpperCase() : 'R';
    final handle = _email.isNotEmpty
        ? _email.split('@').first
        : _name.toLowerCase().replaceAll(' ', '_');
    final totalLikes = _reels.fold<int>(0, (sum, r) => sum + r.likesCount);
    final tabReels = _subTab == 0
        ? _reels
        : _subTab == 1
            ? _reels.where((r) => r.isSaved).toList()
            : _reels.where((r) => r.isLiked).toList();

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                _name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 19),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.visibility_outlined, size: 21),
            tooltip: 'Interests',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ChooseInterestScreen(standaloneEdit: true),
                ),
              );
              _loadProfile();
            },
          ),
          IconButton(
            icon: const Icon(Icons.menu_rounded, size: 23),
            tooltip: 'Settings & Privacy',
            onPressed: _openSettingsScreen,
          ),
        ],
      ),
      body: ResponsiveFrame(
        tabletMaxWidth: 640,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundColor: RoboColors.coral,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                '@$handle · $_role',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RoboColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Inline Stats: Following | Followers | Likes
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Row(
                children: [
                  _statCol('${_interests.length}', 'Following'),
                  Container(width: 1, height: 22, color: RoboColors.borderSubtle),
                  _statCol('${_reels.length}', 'Reels'),
                  Container(width: 1, height: 22, color: RoboColors.borderSubtle),
                  _statCol('$totalLikes', 'Likes'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Outlined Edit Profile + Bookmark Quick Button
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FillProfileScreen(
                          userEmail: _email,
                          standaloneEdit: true,
                        ),
                      ),
                    );
                    _loadProfile();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: RoboColors.borderSubtle),
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text(
                    'Edit profile',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => setState(() => _subTab = 1),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: RoboColors.borderSubtle),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    minimumSize: const Size(44, 42),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Icon(Icons.bookmark_border_rounded, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 3 Icon Sub-Tabs
            Container(
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: RoboColors.borderSubtle),
                  bottom: BorderSide(color: RoboColors.borderSubtle),
                ),
              ),
              child: Row(
                children: [
                  _subTabButton(0, Icons.grid_on_rounded),
                  _subTabButton(1, Icons.bookmark_border_rounded),
                  _subTabButton(2, Icons.favorite_border_rounded),
                ],
              ),
            ),

            if (tabReels.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.video_collection_outlined,
                      size: 46,
                      color: RoboColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _subTab == 0
                          ? 'Share a robot motion demo'
                          : 'No reels in this tab yet',
                      style: const TextStyle(
                        color: RoboColors.textSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _openQuickUpload,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RoboColors.coral,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text(
                        'Upload',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(2),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 2,
                  mainAxisSpacing: 2,
                  childAspectRatio: 0.78,
                ),
                itemCount: tabReels.length,
                itemBuilder: (ctx, i) {
                  final r = tabReels[i];
                  return Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: RoboColors.bgSurface,
                      border: Border.all(color: RoboColors.borderSubtle.withOpacity(0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '🤖 ${r.robotReadinessScore.toInt()}%',
                          style: const TextStyle(
                            color: RoboColors.emerald,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          r.caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white70),
                            const SizedBox(width: 2),
                            Text(
                              '${r.viewsCount}',
                              style: const TextStyle(fontSize: 10.5, color: RoboColors.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Settings and Privacy Screen (Opened via Profile ≡ Menu)
// ---------------------------------------------------------------------------
class SettingsPrivacyScreen extends StatelessWidget {
  final String email;
  final int interestsCount;
  final bool hasPin;
  final Future<void> Function() onProfileUpdated;
  final VoidCallback onLogout;

  const SettingsPrivacyScreen({
    super.key,
    required this.email,
    required this.interestsCount,
    required this.hasPin,
    required this.onProfileUpdated,
    required this.onLogout,
  });

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Text(
        text,
        style: const TextStyle(
          color: RoboColors.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Settings and privacy')),
      body: ResponsiveFrame(
        tabletMaxWidth: 640,
        child: ListView(
          children: [
            _sectionLabel('ACCOUNT'),
            ListTile(
              leading: const Icon(Icons.person_outline_rounded, color: Colors.white),
              title: const Text('Manage account'),
              subtitle: const Text('Name, handle, phone & region'),
              trailing: const Icon(Icons.chevron_right_rounded, color: RoboColors.textMuted),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FillProfileScreen(userEmail: email, standaloneEdit: true),
                  ),
                );
                await onProfileUpdated();
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline_rounded, color: Colors.white),
              title: const Text('Security & PIN'),
              subtitle: Text(hasPin ? '4-digit PIN active' : 'Set a 4-digit quick-lock PIN'),
              trailing: const Icon(Icons.chevron_right_rounded, color: RoboColors.textMuted),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreatePinScreen(standaloneEdit: true)),
                );
                await onProfileUpdated();
              },
            ),
            ListTile(
              leading: const Icon(Icons.interests_outlined, color: Colors.white),
              title: const Text('Robotics interests'),
              subtitle: Text('$interestsCount selected domains'),
              trailing: const Icon(Icons.chevron_right_rounded, color: RoboColors.textMuted),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ChooseInterestScreen(standaloneEdit: true)),
                );
                await onProfileUpdated();
              },
            ),
            const Divider(color: RoboColors.borderSubtle),
            _sectionLabel('CONTENT & ACTIVITY'),
            ListTile(
              leading: const Icon(Icons.notifications_none_rounded, color: Colors.white),
              title: const Text('Push notifications'),
              trailing: const Icon(Icons.chevron_right_rounded, color: RoboColors.textMuted),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('QA & Motion notifications enabled')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.precision_manufacturing_rounded, color: RoboColors.emerald),
              title: const Text('Export robot motion datasets'),
              trailing: const Icon(Icons.chevron_right_rounded, color: RoboColors.textMuted),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('LeRobot & RLDS export available on verified reels')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.slideshow_rounded, color: Colors.white),
              title: const Text('Replay onboarding tour'),
              trailing: const Icon(Icons.chevron_right_rounded, color: RoboColors.textMuted),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                );
              },
            ),
            const Divider(color: RoboColors.borderSubtle),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: RoboColors.coral),
              title: const Text(
                'Log out',
                style: TextStyle(color: RoboColors.coral, fontWeight: FontWeight.w800),
              ),
              onTap: () {
                Navigator.pop(context);
                onLogout();
              },
            ),
          ],
        ),
      ),
    );
  }
}
