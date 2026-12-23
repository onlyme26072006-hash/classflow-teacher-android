import 'package:material_ui/material_ui.dart';

import '../models/classroom_models.dart';
import '../theme/app_theme.dart';
import '../widgets/wavy_widgets.dart';

class HomeHubScreen extends StatelessWidget {
  final ClassRoster? activeRoster;
  final int activeWheelCount;
  final ValueChanged<int> onSelectTab;

  const HomeHubScreen({
    super.key,
    required this.activeRoster,
    required this.activeWheelCount,
    required this.onSelectTab,
  });

  @override
  Widget build(BuildContext context) {
    final includedCount =
        activeRoster?.students.where((s) => s.isIncluded).length ?? 0;
    final totalCount = activeRoster?.students.length ?? 0;

    return Scaffold(
      body: Column(
        children: [
          WavyHeaderBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.32),
                        ),
                      ),
                      child: const Icon(
                        Icons.school_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ClassFlow',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          Text(
                            'Teacher Classroom Toolkit',
                            style: TextStyle(
                              color: Color(0xFFDCEBFF),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => onSelectTab(2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.badge_outlined,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            activeRoster == null
                                ? 'Loading class roster...'
                                : '${activeRoster!.title} • $includedCount/$totalCount active students',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Classroom Tools',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceTint,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '3 Modules',
                          style: TextStyle(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 6, bottom: 8),
                  child: Text(
                    'Select an interactive activity for your lesson.',
                    style: TextStyle(
                      color: AppColors.slateBlue,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                WavyBorderCard(
                  wavePhase: 0.0,
                  borderColor: AppColors.primaryBlue,
                  accentColor: AppColors.skyBlue,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  onTap: () => onSelectTab(1),
                  child: const _FeatureCardContent(
                    indexBadge: '01',
                    icon: Icons.pin_rounded,
                    title: 'Random Number Picker',
                    tag: 'No-Repeat & Team Draw',
                    description:
                        'Pick unique numbers or draw non-repeat teams.',
                  ),
                ),
                const SizedBox(height: 10),
                WavyBorderCard(
                  wavePhase: 1.4,
                  borderColor: AppColors.royalBlue,
                  accentColor: AppColors.brightAzure,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  onTap: () => onSelectTab(2),
                  child: _FeatureCardContent(
                    indexBadge: '02',
                    icon: Icons.groups_rounded,
                    title: 'Auto Team Generator',
                    tag: '$includedCount Active Students',
                    description:
                        'Add students or "No. Name" syntax for random teams.',
                  ),
                ),
                const SizedBox(height: 10),
                WavyBorderCard(
                  wavePhase: 2.8,
                  borderColor: AppColors.brightAzure,
                  accentColor: AppColors.skyBlue,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  onTap: () => onSelectTab(3),
                  child: _FeatureCardContent(
                    indexBadge: '03',
                    icon: Icons.donut_large_rounded,
                    title: 'Spinning Wheel',
                    tag: '$activeWheelCount Wheel Items',
                    description:
                        'Spin custom items and remove landed picks.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCardContent extends StatelessWidget {
  final String indexBadge;
  final IconData icon;
  final String title;
  final String tag;
  final String description;

  const _FeatureCardContent({
    required this.indexBadge,
    required this.icon,
    required this.title,
    required this.tag,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.surfaceTint, Color(0xFFD8E9FF)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.lightBorder),
          ),
          child: Icon(icon, color: AppColors.primaryBlue, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      indexBadge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 3),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.surfaceTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 15,
            color: AppColors.primaryBlue,
          ),
        ),
      ],
    );
  }
}
