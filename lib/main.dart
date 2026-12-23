import 'package:material_ui/material_ui.dart';

import 'models/classroom_models.dart';
import 'screens/home_screen.dart';
import 'screens/random_number_screen.dart';
import 'screens/spinning_wheel_screen.dart';
import 'screens/team_generator_screen.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';
import 'widgets/wavy_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ClassFlowApp());
}

class ClassFlowApp extends StatelessWidget {
  final StorageService? storage;

  const ClassFlowApp({super.key, this.storage});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ClassFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: TeacherShellScreen(storage: storage ?? StorageService()),
    );
  }
}

class TeacherShellScreen extends StatefulWidget {
  final StorageService storage;

  const TeacherShellScreen({super.key, required this.storage});

  @override
  State<TeacherShellScreen> createState() => _TeacherShellScreenState();
}

class _TeacherShellScreenState extends State<TeacherShellScreen> {
  int _currentTab = 0;
  bool _loading = true;

  List<ClassRoster> _rosters = [];
  String _activeRosterId = '';
  List<WheelItem> _wheelItems = [];
  bool _autoRemoveWinner = true;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  Future<void> _loadInitialState() async {
    final rosters = await widget.storage.loadRosters();
    final savedRosterId = await widget.storage.loadActiveRosterId();
    final wheelItems = await widget.storage.loadWheelItems();
    final autoRemove = await widget.storage.loadWheelAutoRemove();

    if (!mounted) return;
    final resolvedId = rosters.any((r) => r.id == savedRosterId)
        ? savedRosterId!
        : rosters.first.id;

    setState(() {
      _rosters = rosters;
      _activeRosterId = resolvedId;
      _wheelItems = wheelItems;
      _autoRemoveWinner = autoRemove;
      _loading = false;
    });
  }

  ClassRoster? get _activeRoster {
    if (_rosters.isEmpty) return null;
    return _rosters.firstWhere(
      (r) => r.id == _activeRosterId,
      orElse: () => _rosters.first,
    );
  }

  void _handleRostersChanged(List<ClassRoster> next) {
    setState(() => _rosters = next);
    widget.storage.saveRosters(next);
  }

  void _handleActiveRosterChanged(String id) {
    setState(() => _activeRosterId = id);
    widget.storage.saveActiveRosterId(id);
  }

  void _handleWheelItemsChanged(List<WheelItem> next) {
    setState(() => _wheelItems = next);
    widget.storage.saveWheelItems(next);
  }

  void _handleAutoRemoveChanged(bool value) {
    setState(() => _autoRemoveWinner = value);
    widget.storage.saveWheelAutoRemove(value);
  }

  void _sendStudentsToWheel(List<Student> students) {
    final nextItems = [
      for (var i = 0; i < students.length; i++)
        WheelItem(
          id: 'w_stu_${DateTime.now().microsecondsSinceEpoch}_$i',
          label: students[i].name,
        ),
    ];
    _handleWheelItemsChanged(nextItems);
    setState(() => _currentTab = 3);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Loaded ${students.length} students into Spinning Wheel.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryBlue),
        ),
      );
    }

    final activeWheelCount = _wheelItems.where((i) => !i.isEliminated).length;

    return Scaffold(
      body: IndexedStack(
        index: _currentTab,
        children: [
          HomeHubScreen(
            activeRoster: _activeRoster,
            activeWheelCount: activeWheelCount,
            onSelectTab: (idx) => setState(() => _currentTab = idx),
          ),
          RandomNumberScreen(storage: widget.storage),
          TeamGeneratorScreen(
            rosters: _rosters,
            activeRosterId: _activeRosterId,
            onRostersChanged: _handleRostersChanged,
            onActiveRosterChanged: _handleActiveRosterChanged,
            onSendStudentsToWheel: _sendStudentsToWheel,
          ),
          SpinningWheelScreen(
            items: _wheelItems,
            autoRemoveWinner: _autoRemoveWinner,
            rosters: _rosters,
            activeRosterId: _activeRosterId,
            onItemsChanged: _handleWheelItemsChanged,
            onAutoRemoveChanged: _handleAutoRemoveChanged,
          ),
        ],
      ),
      bottomNavigationBar: WavyBottomBarShell(
        child: NavigationBar(
          height: 64,
          backgroundColor: Colors.transparent,
          elevation: 0,
          indicatorColor: AppColors.surfaceTint,
          selectedIndex: _currentTab,
          onDestinationSelected: (idx) => setState(() => _currentTab = idx),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined, color: AppColors.slateBlue),
              selectedIcon: Icon(Icons.home_rounded, color: AppColors.primaryBlue),
              label: 'Tools',
            ),
            NavigationDestination(
              icon: Icon(Icons.pin_outlined, color: AppColors.slateBlue),
              selectedIcon: Icon(Icons.pin_rounded, color: AppColors.primaryBlue),
              label: 'Numbers',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined, color: AppColors.slateBlue),
              selectedIcon: Icon(Icons.groups_rounded, color: AppColors.primaryBlue),
              label: 'Teams',
            ),
            NavigationDestination(
              icon: Icon(Icons.donut_large_outlined, color: AppColors.slateBlue),
              selectedIcon: Icon(Icons.donut_large_rounded, color: AppColors.primaryBlue),
              label: 'Wheel',
            ),
          ],
        ),
      ),
    );
  }
}
