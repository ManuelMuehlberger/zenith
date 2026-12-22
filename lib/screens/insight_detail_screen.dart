import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pull_down_button/pull_down_button.dart';

import '../constants/app_constants.dart';
import '../services/insights_service.dart';
import '../theme/app_theme.dart';

const double _insightDetailChartPlotHeight = 350.0;
const double _insightDetailChartBottomInset = 16.0;
const double _insightDetailChartAxisWidth = 40.0;
const double _insightDetailChartGap = 8.0;
const double _insightDetailChartEdgePadding = 12.0;

@visibleForTesting
double get insightDetailChartSectionHeight =>
    _insightDetailChartPlotHeight + _insightDetailChartBottomInset;

@visibleForTesting
int resolveInsightDetailMonthsToFetch(String timeframe) {
  switch (timeframe) {
    case '1W':
      return 1;
    case '1M':
      return 1;
    case '3M':
      return 3;
    case '6M':
      return 6;
    case '1Y':
      return 12;
    case '2Y':
      return 24;
    case 'All':
      return 999;
    default:
      return 6;
  }
}

@visibleForTesting
String formatInsightDetailSummaryText({
  required String title,
  required String summary,
}) {
  if (summary.isEmpty) {
    return summary;
  }

  switch (summary) {
    case 'Avg / Week':
      return 'average ${title.toLowerCase()} per week';
    case 'Avg / Month':
      return 'average ${title.toLowerCase()} per month';
    case 'Avg / Workout':
      return 'average per workout';
    case 'Avg Sets / Workout':
      return 'average sets per workout';
    default:
      return summary[0].toLowerCase() + summary.substring(1);
  }
}

@visibleForTesting
double calculateInsightDetailChartViewportWidth({
  required double availableWidth,
  required bool hasAxis,
}) {
  final axisFootprint = hasAxis
      ? _insightDetailChartAxisWidth + _insightDetailChartGap
      : 0.0;
  return math.max(availableWidth - axisFootprint, 0.0);
}

@visibleForTesting
double calculateInsightDetailChartContentWidth({
  required double availableWidth,
  required bool hasAxis,
  required int dataCount,
  required double itemWidth,
}) {
  final viewportWidth = calculateInsightDetailChartViewportWidth(
    availableWidth: availableWidth,
    hasAxis: hasAxis,
  );
  final desiredWidth = dataCount > 0
      ? (dataCount * itemWidth) + (_insightDetailChartEdgePadding * 2)
      : viewportWidth;
  return math.max(viewportWidth, desiredWidth);
}

class InsightDetailScreen extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color color;
  final String unit;
  final Map<String, dynamic> initialFilters;
  final Future<dynamic> Function(
    String timeframe,
    int months,
    Map<String, dynamic> filters,
  )
  dataFetcher;
  final Widget Function(
    BuildContext context,
    dynamic data,
    String timeframe,
    int months,
  )
  chartBuilder;
  final Widget? Function(
    BuildContext context,
    dynamic data,
    String timeframe,
    int months,
  )?
  axisBuilder;
  final String Function(dynamic data, String timeframe) mainValueBuilder;
  final String Function(dynamic data, String timeframe) subLabelBuilder;
  final int Function(dynamic data)? dataCountBuilder;
  final double Function(String timeframe)? itemWidthBuilder;
  final String? heroTag;
  final bool showFilters;

  const InsightDetailScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.unit,
    this.initialFilters = const {},
    required this.dataFetcher,
    required this.chartBuilder,
    this.axisBuilder,
    required this.mainValueBuilder,
    required this.subLabelBuilder,
    this.dataCountBuilder,
    this.itemWidthBuilder,
    this.heroTag,
    this.showFilters = true,
  });

  @override
  State<InsightDetailScreen> createState() => _InsightDetailScreenState();
}

class _InsightDetailScreenState extends State<InsightDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  String _selectedTimeframe = '6M';
  int _selectedMonths = 6;
  dynamic _data;
  bool _isLoading = true;

  // Filters
  String? _selectedWorkoutName;
  String? _selectedMuscleGroup;
  String? _selectedEquipment;
  bool? _selectedBodyWeight;
  String? _selectedExerciseName;
  List<String> _availableWorkoutNames = [];

  final List<Map<String, dynamic>> _timeframeOptions = [
    {'label': '1W', 'months': 0},
    {'label': '1M', 'months': 1},
    {'label': '3M', 'months': 3},
    {'label': '6M', 'months': 6},
    {'label': '1Y', 'months': 12},
    {'label': '2Y', 'months': 24},
    {'label': 'All', 'months': 999},
  ];

  @override
  void initState() {
    super.initState();
    _initializeFilters();
    if (widget.showFilters) {
      _loadAvailableWorkouts();
    }
    _loadData();
  }

  void _initializeFilters() {
    _selectedWorkoutName = widget.initialFilters['workoutName'];
    _selectedMuscleGroup = widget.initialFilters['muscleGroup'];
    _selectedEquipment = widget.initialFilters['equipment'];
    _selectedBodyWeight = widget.initialFilters['isBodyWeight'];
    _selectedExerciseName = widget.initialFilters['exerciseName'];

    // Also initialize timeframe if passed in initialFilters (optional, but good for consistency)
    if (widget.initialFilters.containsKey('timeframe')) {
      _selectedTimeframe = widget.initialFilters['timeframe'];
      // Map timeframe to months
      final option = _timeframeOptions.firstWhere(
        (opt) => opt['label'] == _selectedTimeframe,
        orElse: () => {'months': 6},
      );
      _selectedMonths = option['months'];
    }
  }

  Future<void> _loadAvailableWorkouts() async {
    final names = await InsightsService.instance.getAvailableWorkoutNames();
    if (mounted) {
      setState(() {
        _availableWorkoutNames = names;
      });
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final filters = {
        'workoutName': _selectedWorkoutName,
        'muscleGroup': _selectedMuscleGroup,
        'equipment': _selectedEquipment,
        'isBodyWeight': _selectedBodyWeight,
        'exerciseName': _selectedExerciseName,
      };

      final monthsToFetch = resolveInsightDetailMonthsToFetch(
        _selectedTimeframe,
      );

      final data = await widget.dataFetcher(
        _selectedTimeframe,
        monthsToFetch,
        filters,
      );
      if (mounted) {
        setState(() {
          _data = data;
          _isLoading = false;
        });

        // Scroll to the end (most recent data) after the layout is built
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            // Calculate scroll position based on timeframe
            // We want to show the selected timeframe at the end
            // But allow scrolling back further if data exists

            // For now, just jump to end as requested, but we could calculate offset
            // based on item width * number of items in selected timeframe
            _scrollController.jumpTo(
              _scrollController.position.maxScrollExtent,
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading data: $e')));
      }
    }
  }

  void _onTimeframeChanged(String label, int months) {
    setState(() {
      _selectedTimeframe = label;
      _selectedMonths = months;
    });
    _loadData();
  }

  void _onWorkoutFilterChanged(String? workoutName) {
    setState(() {
      _selectedWorkoutName = workoutName;
    });
    _loadData();
  }

  void _onMuscleFilterChanged(String? muscleGroup) {
    setState(() {
      _selectedMuscleGroup = muscleGroup;
    });
    _loadData();
  }

  void _onEquipmentFilterChanged(String? equipment) {
    setState(() {
      _selectedEquipment = equipment;
    });
    _loadData();
  }

  void _onBodyWeightFilterChanged() {
    setState(() {
      _selectedBodyWeight = _selectedBodyWeight == true ? null : true;
    });
    _loadData();
  }

  void _clearAllFilters() {
    setState(() {
      _selectedWorkoutName = null;
      _selectedMuscleGroup = null;
      _selectedEquipment = null;
      _selectedBodyWeight = null;
    });
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = Theme.of(context).scaffoldBackgroundColor;
    final textTheme = context.appText;
    final appColors = context.appColors;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        leading: IconButton(
          icon: Icon(
            CupertinoIcons.xmark_circle_fill,
            color: appColors.textSecondary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        elevation: 0,
      ),
      body: Hero(
        tag: widget.heroTag ?? 'insight_card_${widget.title}',
        child: Material(
          color: backgroundColor,
          child: Column(
            children: [
              _buildControls(),

              Expanded(
                child: _isLoading
                    ? const Center(child: CupertinoActivityIndicator())
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header
                            Row(
                              children: [
                                Icon(
                                  widget.icon,
                                  color: widget.color,
                                  size: 24,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  widget.title,
                                  style: textTheme.titleLarge!.copyWith(
                                    color: widget.color,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),

                            // Main Stats
                            if (_data != null) ...[
                              _buildHeadlineSummary(
                                context,
                                value: widget.mainValueBuilder(
                                  _data,
                                  _selectedTimeframe,
                                ),
                                summary: widget.subLabelBuilder(
                                  _data,
                                  _selectedTimeframe,
                                ),
                              ),
                              const SizedBox(height: 32),
                            ],

                            // Chart
                            if (_data != null) _buildChartSection(context),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeadlineSummary(
    BuildContext context, {
    required String value,
    required String summary,
  }) {
    final textTheme = context.appText;
    final appColors = context.appColors;
    final formattedSummary = formatInsightDetailSummaryText(
      title: widget.title,
      summary: summary,
    );

    if (formattedSummary.isEmpty) {
      return Text(
        value,
        style: textTheme.displaySmall!.copyWith(
          color: appColors.textPrimary,
          fontSize: 34,
          letterSpacing: -0.5,
        ),
      );
    }

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: textTheme.displaySmall!.copyWith(
              color: appColors.textPrimary,
              fontSize: 34,
              letterSpacing: -0.5,
            ),
          ),
          const WidgetSpan(child: SizedBox(width: 12)),
          TextSpan(
            text: formattedSummary,
            style: textTheme.titleMedium!.copyWith(
              color: appColors.textTertiary,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ],
      ),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildChartSection(BuildContext context) {
    final axisWidget = widget.axisBuilder?.call(
      context,
      _data,
      _selectedTimeframe,
      _selectedMonths,
    );
    final hasAxis = axisWidget != null;
    final itemWidth = widget.itemWidthBuilder?.call(_selectedTimeframe) ?? 50.0;
    final dataCount = widget.dataCountBuilder?.call(_data) ?? 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = calculateInsightDetailChartViewportWidth(
          availableWidth: constraints.maxWidth,
          hasAxis: hasAxis,
        );
        final contentWidth = calculateInsightDetailChartContentWidth(
          availableWidth: constraints.maxWidth,
          hasAxis: hasAxis,
          dataCount: dataCount,
          itemWidth: itemWidth,
        );

        return SizedBox(
          height: insightDetailChartSectionHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasAxis)
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: _insightDetailChartBottomInset,
                  ),
                  child: SizedBox(
                    width: _insightDetailChartAxisWidth,
                    height: _insightDetailChartPlotHeight,
                    child: axisWidget,
                  ),
                ),
              if (hasAxis) const SizedBox(width: _insightDetailChartGap),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: viewportWidth),
                    child: SizedBox(
                      width: contentWidth,
                      height: insightDetailChartSectionHeight,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: _insightDetailChartEdgePadding,
                          right: _insightDetailChartEdgePadding,
                          bottom: _insightDetailChartBottomInset,
                        ),
                        child: SizedBox.expand(
                          child: widget.chartBuilder(
                            context,
                            _data,
                            _selectedTimeframe,
                            _selectedMonths,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilters() {
    final scheme = context.appScheme;
    final appColors = context.appColors;
    final dividerColor = Theme.of(context).dividerColor;

    final muscleGroups = AppMuscleGroup.values
        .where((group) => group != AppMuscleGroup.na)
        .map((group) => group.displayName)
        .toList();

    final equipmentList = EquipmentType.values
        .map((equipment) => equipment.displayName)
        .toList();

    final bool hasAnyFilter =
        _selectedWorkoutName != null ||
        _selectedMuscleGroup != null ||
        _selectedEquipment != null ||
        _selectedBodyWeight != null;

    return Container(
      height: 50,
      margin: const EdgeInsets.only(bottom: 8.0),
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (hasAnyFilter) ...[
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _clearAllFilters,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: dividerColor, width: 0.5),
                      ),
                      child: Icon(
                        CupertinoIcons.xmark,
                        size: 16,
                        color: appColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                // Exercise Filter (Read-only/Preselected)
                if (_selectedExerciseName != null) ...[
                  _buildFilterTag(
                    context: context,
                    title: 'Exercise',
                    isSelected: true,
                    items: [_selectedExerciseName!],
                    onItemSelected: (val) {}, // Read-only
                    selectedItem: _selectedExerciseName,
                  ),
                  const SizedBox(width: 8),
                ],
                // Workout Filter
                _buildFilterTag(
                  context: context,
                  title: 'Workout',
                  isSelected: _selectedWorkoutName != null,
                  items: _availableWorkoutNames,
                  onItemSelected: (val) => _onWorkoutFilterChanged(
                    val == _selectedWorkoutName ? null : val,
                  ),
                  selectedItem: _selectedWorkoutName,
                ),
                const SizedBox(width: 8),
                // Muscle Filter
                _buildFilterTag(
                  context: context,
                  title: 'Muscle',
                  isSelected: _selectedMuscleGroup != null,
                  items: muscleGroups,
                  onItemSelected: (val) => _onMuscleFilterChanged(
                    val == _selectedMuscleGroup ? null : val,
                  ),
                  selectedItem: _selectedMuscleGroup,
                ),
                const SizedBox(width: 8),
                // Equipment Filter
                _buildFilterTag(
                  context: context,
                  title: 'Equipment',
                  isSelected: _selectedEquipment != null,
                  items: equipmentList,
                  onItemSelected: (val) => _onEquipmentFilterChanged(
                    val == _selectedEquipment ? null : val,
                  ),
                  selectedItem: _selectedEquipment,
                ),
                const SizedBox(width: 8),
                // Bodyweight Filter
                _buildBodyweightTag(
                  context: context,
                  isSelected: _selectedBodyWeight == true,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildTimeframeDropdown(context),
        ],
      ),
    );
  }

  Widget _buildControls() {
    if (widget.showFilters) {
      return _buildFilters();
    }

    return Container(
      height: 50,
      margin: const EdgeInsets.only(bottom: 8.0),
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      alignment: Alignment.centerRight,
      child: _buildTimeframeDropdown(context),
    );
  }

  Widget _buildFilterTag({
    required BuildContext context,
    required String title,
    required bool isSelected,
    required List<String> items,
    required Function(String) onItemSelected,
    required String? selectedItem,
  }) {
    final scheme = context.appScheme;
    final textTheme = context.appText;
    final appColors = context.appColors;
    final dividerColor = Theme.of(context).dividerColor;

    return PullDownButton(
      itemBuilder: (context) => items
          .map(
            (item) => PullDownMenuItem.selectable(
              title: item,
              selected: selectedItem == item,
              onTap: () => onItemSelected(item),
            ),
          )
          .toList(),
      buttonBuilder: (context, showMenu) => CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: showMenu,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? scheme.primary : scheme.surface,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(
              color: isSelected ? scheme.primary : dividerColor,
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isSelected ? selectedItem! : title,
                style: textTheme.bodyMedium!.copyWith(
                  color: isSelected
                      ? scheme.onPrimary
                      : appColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w600 : null,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                CupertinoIcons.chevron_down,
                size: 12,
                color: isSelected ? scheme.onPrimary : appColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBodyweightTag({
    required BuildContext context,
    required bool isSelected,
  }) {
    final scheme = context.appScheme;
    final textTheme = context.appText;
    final appColors = context.appColors;
    final dividerColor = Theme.of(context).dividerColor;

    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: _onBodyWeightFilterChanged,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? scheme.primary : scheme.surface,
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(
            color: isSelected ? scheme.primary : dividerColor,
            width: 0.5,
          ),
        ),
        child: Text(
          'Bodyweight',
          style: textTheme.bodyMedium!.copyWith(
            color: isSelected ? scheme.onPrimary : appColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w600 : null,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildTimeframeDropdown(BuildContext context) {
    final scheme = context.appScheme;
    final textTheme = context.appText;
    final appColors = context.appColors;
    final dividerColor = Theme.of(context).dividerColor;

    return PullDownButton(
      itemBuilder: (context) => _timeframeOptions
          .map(
            (option) => PullDownMenuItem.selectable(
              title: option['label'],
              selected: _selectedTimeframe == option['label'],
              onTap: () =>
                  _onTimeframeChanged(option['label'], option['months']),
            ),
          )
          .toList(),
      buttonBuilder: (context, showMenu) => CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: showMenu,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(8.0),
            border: Border.all(color: dividerColor, width: 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _selectedTimeframe,
                style: textTheme.bodyMedium!.copyWith(
                  color: appColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                CupertinoIcons.chevron_down,
                size: 16,
                color: appColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
