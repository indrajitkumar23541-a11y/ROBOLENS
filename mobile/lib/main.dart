import 'package:flutter/material.dart';
import 'core/networking/api_client.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/robolens_widgets.dart';
import 'features/authentication/screens/create_pin_screen.dart';
import 'features/authentication/screens/lets_you_in_screen.dart';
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
  List<TaskModel> _tasks = [];
  List<String> _interests = [];
  String _selectedCat = 'ALL';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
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
      if (_selectedCat != 'ALL') return t.category == _selectedCat;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        title: const Text('Discover Tasks'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadTasks),
        ],
      ),
      body: ResponsiveFrame(
        tabletMaxWidth: 780,
        child: RefreshIndicator(
          onRefresh: _loadTasks,
          color: RoboColors.coral,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [RoboColors.coral, RoboColors.coralBright],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Every Action Teaches AI.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _interests.isNotEmpty
                          ? 'Personalized for ${_interests.length} selected robotics domains.'
                          : 'Record real-world human demonstrations for Physical AI training.',
                      style: TextStyle(color: Colors.white.withOpacity(0.92), fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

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
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: active ? RoboColors.coral : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: RoboColors.coral),
                          ),
                          child: Text(
                            cat.replaceAll('_', ' ').toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : RoboColors.coral,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CoralDottedSpinner()),
                )
              else
                ...filtered.map(
                  (task) => Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: RoboColors.coralSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  task.category.toUpperCase().replaceAll('_', ' '),
                                  style: const TextStyle(
                                    color: RoboColors.coralBright,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                '₹${task.rewardAmount.toInt()}',
                                style: const TextStyle(
                                  color: RoboColors.emerald,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            task.title,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            task.description,
                            style: const TextStyle(color: RoboColors.textSecondary, fontSize: 13),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.timer_outlined, size: 15, color: RoboColors.textMuted),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${task.expectedDurationMin}–${task.expectedDurationMax}s',
                                    style: const TextStyle(color: RoboColors.textMuted, fontSize: 12),
                                  ),
                                ],
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TaskDetailScreen(task: task),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: RoboColors.coral,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: const Text(
                                  'View & Record',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(
        title: const Text('Submissions Inbox'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _loadSubmissions),
        ],
      ),
      body: ResponsiveFrame(
        tabletMaxWidth: 780,
        child: RefreshIndicator(
          onRefresh: _loadSubmissions,
          color: RoboColors.coral,
          child: _isLoading
              ? const Center(child: CoralDottedSpinner())
              : _submissions.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.video_library_outlined, size: 60, color: Colors.white24),
                            SizedBox(height: 12),
                            Text(
                              'No recorded demonstrations yet.',
                              style: TextStyle(color: RoboColors.textSecondary, fontSize: 15),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Tap the coral + button below to record your first task.',
                              style: TextStyle(color: RoboColors.textMuted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _submissions.length,
                      itemBuilder: (context, index) {
                        final s = _submissions[index];
                        final color = _getStatusColor(s.status);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            onTap: () => _inspectSubmission(s),
                            contentPadding: const EdgeInsets.all(16),
                            title: Text(
                              'Episode ${_shortEpisodeId(s.episodeId)}',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text('Task: ${s.taskId}'),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.15),
                                border: Border.all(color: color),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                s.status,
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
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
  bool _hasPin = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final res = await _apiClient.getProfile();
    final interests = await TokenStorage.getInterests();
    final pin = await TokenStorage.getPin();
    if (!mounted) return;
    setState(() {
      _interests = interests;
      _hasPin = pin != null && pin.isNotEmpty;
      if (res.success && res.data != null) {
        _name = res.data!['full_name'] ?? _name;
        _email = res.data!['email'] ?? '';
        _role = res.data!['role'] ?? 'CONTRIBUTOR';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final initial = _name.isNotEmpty ? _name[0].toUpperCase() : 'R';
    return Scaffold(
      backgroundColor: RoboColors.bgCanvas,
      appBar: AppBar(title: const Text('Profile & Security')),
      body: ResponsiveFrame(
        tabletMaxWidth: 640,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: CircleAvatar(
                radius: 46,
                backgroundColor: RoboColors.coral,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                _name,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                _email.isNotEmpty ? '$_email · $_role' : _role,
                style: const TextStyle(color: RoboColors.textMuted, fontSize: 13),
              ),
            ),
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded, color: RoboColors.coral),
                    title: const Text('Fill / Edit Profile'),
                    subtitle: const Text('Name, handle, phone & workspace region'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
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
                  ),
                  const Divider(height: 1, color: RoboColors.borderSubtle),
                  ListTile(
                    leading: const Icon(Icons.interests_outlined, color: RoboColors.coral),
                    title: const Text('Robotics Interests'),
                    subtitle: Text(
                      _interests.isEmpty
                          ? 'Personalize your task feed'
                          : '${_interests.length} selected domains',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ChooseInterestScreen(standaloneEdit: true),
                        ),
                      );
                      _loadProfile();
                    },
                  ),
                  const Divider(height: 1, color: RoboColors.borderSubtle),
                  ListTile(
                    leading: const Icon(Icons.pin_outlined, color: RoboColors.coral),
                    title: const Text('Security PIN'),
                    subtitle: Text(_hasPin ? '4-digit PIN active' : 'Set a 4-digit quick-lock PIN'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CreatePinScreen(standaloneEdit: true),
                        ),
                      );
                      _loadProfile();
                    },
                  ),
                  const Divider(height: 1, color: RoboColors.borderSubtle),
                  ListTile(
                    leading: const Icon(Icons.slideshow_rounded, color: RoboColors.textSecondary),
                    title: const Text('Replay Onboarding Tour'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                      );
                    },
                  ),
                  const Divider(height: 1, color: RoboColors.borderSubtle),
                  ListTile(
                    leading: const Icon(Icons.logout_rounded, color: RoboColors.coral),
                    title: const Text(
                      'Sign Out Session',
                      style: TextStyle(color: RoboColors.coral, fontWeight: FontWeight.w700),
                    ),
                    onTap: widget.onLogout,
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
