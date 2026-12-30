import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/muscle.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'figure_step.dart';
import 'first_start_save.dart';
import 'goal_step.dart';
import 'gym_step.dart';
import 'plan_step.dart';
import 'retry_sheet.dart';
import 'step_frame.dart';
import 'weight_step.dart';
import 'welcome_step.dart';

enum _Step { welcome, name, figure, weight, gym, goal, plan }

/// The pages before there is a profile. Every answer is kept here, so that back
/// never loses one.
// policy: allow-public-api the page of the app without a profile.
class FirstStartPage extends StatefulWidget {
  const FirstStartPage({super.key});

  @override
  State<FirstStartPage> createState() => _FirstStartPageState();
}

class _FirstStartPageState extends State<FirstStartPage> {
  final _name = TextEditingController();
  var _step = _Step.welcome;
  FigureShape? _figure;
  var _unit = WeightUnit.kg;

  /// Kept in kg, so that switching the unit back and forth changes nothing.
  var _kg = 78.4;
  var _weighed = false;

  /// The gym, the plate colours and the rest, from the first time they are
  /// read.
  Profile? _gym;
  var _goal = 3;
  StarterPlan? _plan;

  /// While a backup is read or the answers are written, a second tap does
  /// nothing.
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// The settings the profile starts with, in the chosen unit.
  Profile get _settings =>
      (_gym ??= AppScope.of(context).profile.newProfile).copyWith(unit: _unit);

  void _go(_Step step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step = step);
  }

  void _back() => _go(_Step.values[_step.index - 1]);
  void _next() => _go(_Step.values[_step.index + 1]);

  void _leaveWeight({required bool weighed}) {
    _weighed = weighed;
    _next();
  }

  Future<void> _restore() async {
    if (_busy) return;
    _busy = true;
    final stores = AppScope.of(context);
    BackupResult result;
    try {
      result = await stores.backup.restore();
    } catch (_) {
      result = BackupResult.failed;
    }
    _busy = false;
    if (!mounted) return;
    // A backup can bring a gym without a profile.
    if (result == BackupResult.done) _gym = null;
    final note = restoreNote(
      result,
      hasProfile: stores.profile.profile != null,
    );
    if (note == null) return;
    showZNote(
      context,
      note,
      icon: result == BackupResult.done ? ZIcon.check : null,
    );
  }

  Future<void> _finish() async {
    if (_busy) return;
    _busy = true;
    // The app leaves this page as soon as the profile is saved. What failed
    // after that needs a context which stays.
    final route = ModalRoute.of(context)?.subtreeContext ?? context;
    final stores = AppScope.of(context);
    final bodyWeight = _weighed ? _kg : null;
    final plan = _plan;
    final failed = await saveFirstStart(
      stores,
      profile: _settings.copyWith(
        name: _name.text.trim(),
        figure: _figure,
        weeklyGoal: _goal,
      ),
      bodyWeight: bodyWeight,
      plan: plan,
    );
    if (failed.isEmpty || !route.mounted) return;
    if (failed.first == FirstStartPart.profile) {
      _busy = false;
      showZNote(route, failed.first.problem);
    } else {
      showRetrySheet(
        route,
        stores,
        failed: failed,
        bodyWeight: bodyWeight,
        plan: plan,
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == _Step.welcome,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: KeyedSubtree(key: ValueKey(_step), child: _page()),
  );

  Widget _page() => switch (_step) {
    _Step.welcome => WelcomeStep(
      onStart: _next,
      onRestore: () => unawaited(_restore()),
    ),
    _Step.name => _nameStep(),
    _Step.figure => _framed(
      title: 'Choose your figure',
      bottom: ZButton('Continue', onPressed: _figure == null ? null : _next),
      child: FigureStep(
        selected: _figure,
        onSelected: (figure) => setState(() => _figure = figure),
      ),
    ),
    _Step.weight => _weightStep(),
    _Step.gym => _framed(
      title: 'Your gym',
      bottom: ZButton('Continue', onPressed: _next),
      child: GymStep(
        profile: _settings,
        onChanged: (gym) => setState(() => _gym = gym),
      ),
    ),
    _Step.goal => _framed(
      title: 'How often do you want to train?',
      bottom: ZButton('Continue', onPressed: _next),
      child: GoalStep(
        goal: _goal,
        onChanged: (goal) => setState(() => _goal = goal),
      ),
    ),
    _Step.plan => _framed(
      title: 'How do you want to start?',
      bottom: ZButton('Continue', onPressed: () => unawaited(_finish())),
      child: PlanStep(
        next: AppScope.of(context).plans.draftPlan(),
        selected: _plan,
        onSelected: (plan) => setState(() => _plan = plan),
      ),
    ),
  };

  Widget _framed({
    required String title,
    required Widget child,
    required Widget bottom,
  }) => StepFrame(
    step: _step.index,
    title: title,
    onBack: _back,
    bottom: bottom,
    child: child,
  );

  Widget _nameStep() => ValueListenableBuilder(
    valueListenable: _name,
    builder: (context, value, _) => _framed(
      title: "What's your name?",
      bottom: ZButton(
        'Continue',
        onPressed: value.text.trim().isEmpty ? null : _next,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ZSize.margin - 4,
          26,
          ZSize.margin - 4,
          0,
        ),
        child: ZTextField(
          label: 'Your name',
          hint: 'Name',
          kind: ZFieldKind.title,
          controller: _name,
        ),
      ),
    ),
  );

  Widget _weightStep() => _framed(
    title: 'Your body weight',
    bottom: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        ZButton('Continue', onPressed: () => _leaveWeight(weighed: true)),
        ZButton(
          'Skip',
          kind: ZButtonKind.quiet,
          onPressed: () => _leaveWeight(weighed: false),
        ),
      ],
    ),
    child: WeightStep(
      kg: _kg,
      unit: _unit,
      onKg: (kg) => setState(() => _kg = kg),
      onUnit: (unit) => setState(() => _unit = unit),
    ),
  );
}
