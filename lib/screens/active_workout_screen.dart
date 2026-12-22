import 'dart:async';

// policy: no-test-needed screen composition tested via integration tests

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';
import '../models/workout_template.dart';
import '../services/reorder_service.dart';
import '../services/user_service.dart';
import '../services/workout_session_service.dart';
import '../services/workout_template_service.dart';
import '../theme/app_theme.dart';
import '../utils/navigation_helper.dart';
import '../widgets/active_workout/active_workout_sections.dart';
import 'exercise_picker_screen.dart';
import 'workout_completion_screen.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  final Workout session;

  const ActiveWorkoutScreen({super.key, required this.session});

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  static final Logger _logger = Logger('ActiveWorkoutScreen');
  final Set<int> _expandedNotes = {};
  late Workout _currentSession;
  int? _draggingIndex;

  @override
  void initState() {
    super.initState();
    // Use the latest active session if available, otherwise fall back to widget.session
    final activeSession = WorkoutSessionService.instance.currentSession;
    _currentSession = activeSession ?? widget.session;
    _logger.info(
      'Opening active workout session '
      'sessionId=${_currentSession.id} '
      'exercises=${_currentSession.exercises.length} '
      'source=${activeSession != null ? 'service' : 'widget'}',
    );
    ReorderService.instance.addListener(_onReorderServiceChange);
    WorkoutSessionService.instance.addListener(_onSessionChange);
  }

  /// The service holds the session. Keep showing the last one while this screen
  /// closes after the workout is finished or aborted.
  void _onSessionChange() {
    final session = WorkoutSessionService.instance.currentSession;
    if (session != null && mounted) {
      setState(() => _currentSession = session);
    }
  }

  void _onReorderServiceChange() {
    if (mounted) {
      _logger.fine(
        'Reorder service updated: isReorderMode=${ReorderService.instance.isReorderMode}',
      );
      setState(() {});
    }
  }

  @override
  void dispose() {
    _logger.fine(
      'Disposing active workout screen for session ${_currentSession.id}',
    );
    ReorderService.instance.removeListener(_onReorderServiceChange);
    WorkoutSessionService.instance.removeListener(_onSessionChange);
    if (ReorderService.instance.isReorderMode) {
      ReorderService.instance.toggleReorderMode();
    }
    super.dispose();
  }

  void _toggleNotesExpansion(int exerciseIndex) {
    setState(() {
      if (_expandedNotes.contains(exerciseIndex)) {
        _expandedNotes.remove(exerciseIndex);
        _logger.finer('Collapsed notes for exercise index $exerciseIndex');
      } else {
        _expandedNotes.add(exerciseIndex);
        _logger.finer('Expanded notes for exercise index $exerciseIndex');
      }
    });
  }

  void _toggleReorderMode() {
    _logger.info(
      'Toggling reorder mode for session ${_currentSession.id}: '
      'current=${ReorderService.instance.isReorderMode}',
    );
    ReorderService.instance.toggleReorderMode();
  }

  @override
  Widget build(BuildContext context) {
    final String weightUnit =
        (UserService.instance.currentProfile?.units == Units.imperial)
        ? 'lbs'
        : 'kg';

    return Scaffold(
      body: ActiveWorkoutScaffoldBody(
        session: _currentSession,
        expandedNotes: _expandedNotes,
        draggingIndex: _draggingIndex,
        weightUnit: weightUnit,
        onToggleNotes: _toggleNotesExpansion,
        onUpdateSet: _updateSet,
        onToggleSetCompletion: _toggleSetCompletion,
        onAddSet: _addSet,
        onRemoveSet: _removeSet,
        onReorder: (oldIndex, newIndex) {
          setState(() {
            _draggingIndex = null;
          });
          _onReorderExercises(oldIndex, newIndex);
        },
        onReorderStart: (index) {
          setState(() {
            _draggingIndex = index;
          });
        },
        onReorderEnd: (index) {
          setState(() {
            _draggingIndex = null;
          });
        },
        onToggleReorderMode: _toggleReorderMode,
        onFinishWorkout: _showFinishWorkoutDialog,
        onAddExercise: _addExercise,
        onAbortWorkout: _showAbortWorkoutDialog,
      ),
    );
  }

  void _updateSet(
    String exerciseId,
    String setId, {
    int? reps,
    double? weight,
    int? durationSeconds,
    int? difficulty,
    bool? isCompleted,
    Set<SetValue> cleared = const {},
  }) {
    _logger.fine(
      'Updating set $setId for exercise $exerciseId '
      'reps=$reps weight=$weight duration=$durationSeconds '
      'difficulty=$difficulty isCompleted=$isCompleted',
    );
    unawaited(
      WorkoutSessionService.instance.updateSet(
        exerciseId,
        setId,
        actualReps: reps,
        actualWeight: weight,
        actualDurationSeconds: durationSeconds,
        actualDifficulty: difficulty,
        isCompleted: isCompleted,
        cleared: cleared,
      ),
    );
  }

  void _toggleSetCompletion(String exerciseId, String setId) {
    unawaited(
      WorkoutSessionService.instance.toggleSetCompletion(exerciseId, setId),
    );
  }

  void _addSet(String exerciseId) {
    unawaited(WorkoutSessionService.instance.addSet(exerciseId));
  }

  void _removeSet(String exerciseId, String setId) {
    unawaited(WorkoutSessionService.instance.removeSet(exerciseId, setId));
  }

  void _onReorderExercises(int oldIndex, int newIndex) {
    _logger.info(
      'Reordering exercises in session ${_currentSession.id}: '
      'oldIndex=$oldIndex newIndex=$newIndex',
    );
    unawaited(
      WorkoutSessionService.instance.moveExercise(
        _currentSession.exercises[oldIndex].id,
        newIndex > oldIndex ? newIndex - 1 : newIndex,
      ),
    );
  }

  void _addExercise() {
    unawaited(_addExerciseAsync());
  }

  Future<void> _addExerciseAsync() async {
    _logger.info('Opening exercise picker for session ${_currentSession.id}');
    final selectedExercises = await Navigator.push<List<Exercise>>(
      context,
      MaterialPageRoute(
        builder: (context) => const ExercisePickerScreen(multiSelect: true),
      ),
    );

    if (selectedExercises == null || selectedExercises.isEmpty) {
      _logger.fine('Exercise picker closed without selecting exercises');
      return;
    }
    _logger.info(
      'Adding ${selectedExercises.length} exercise(s) to session ${_currentSession.id}',
    );
    await WorkoutSessionService.instance.addExercises(selectedExercises);
  }

  void _showFinishWorkoutDialog() {
    _logger.fine(
      'Showing finish workout dialog for session ${_currentSession.id}',
    );
    if (_currentSession.exercises.isEmpty || _currentSession.totalSets == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Add at least one exercise before finishing.'),
          backgroundColor: context.appScheme.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      return;
    }
    showCupertinoDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => CupertinoAlertDialog(
        title: Text('Finish Workout', style: dialogContext.appText.titleMedium),
        content: Text(
          'Are you sure you want to finish this workout?',
          style: dialogContext.appText.bodyLarge,
        ),
        actions: <CupertinoDialogAction>[
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('Finish'),
            onPressed: () {
              Navigator.pop(dialogContext);
              if (mounted) {
                unawaited(_checkForRoutineUpdatesAndFinish());
              }
            },
          ),
        ],
      ),
    );
  }

  void _showAbortWorkoutDialog() {
    _logger.warning(
      'Showing abort workout dialog for session ${_currentSession.id}',
    );
    showCupertinoDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => CupertinoAlertDialog(
        title: Text('Abort Workout', style: dialogContext.appText.titleMedium),
        content: Text(
          'Are you sure? All progress will be lost.',
          style: dialogContext.appText.bodyLarge,
        ),
        actions: <CupertinoDialogAction>[
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: const Text('Abort'),
            onPressed: () async {
              final navigator = Navigator.of(dialogContext);
              navigator.pop();
              _logger.warning(
                'Aborting active workout session ${_currentSession.id}',
              );
              await WorkoutSessionService.instance.clearActiveSession(
                deleteFromDb: true,
              );
              if (mounted) {
                // Navigate back to home and clear the entire navigation stack
                unawaited(
                  navigator.pushNamedAndRemoveUntil('/', (route) => false),
                );
                // Ensure we go to the home tab
                NavigationHelper.goToHomeTab();
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _checkForRoutineUpdatesAndFinish() async {
    _logger.info('Preparing to finish workout session ${_currentSession.id}');
    WorkoutTemplate? originalTemplate;

    if (_currentSession.templateId != null) {
      _logger.fine(
        'Loading source template ${_currentSession.templateId} before finish',
      );
      originalTemplate = await WorkoutTemplateService.instance
          .getWorkoutTemplateById(_currentSession.templateId!);
    }

    if (originalTemplate == null) {
      _logger.fine(
        'No source template found. Proceeding directly to completion',
      );
      await _finishWorkout();
      return;
    }

    // TODO: Implement template comparison logic
    // This would require loading the template's exercises from WorkoutExerciseDao
    // and comparing them with the current session's exercises
    // For now, we'll just finish the workout without the update dialog
    await _finishWorkout();
  }

  Future<void> _finishWorkout() async {
    if (!mounted) {
      _logger.fine('Skipping finish workout because widget is unmounted');
      return;
    }

    _logger.info(
      'Navigating to workout completion for session ${_currentSession.id}',
    );
    if (ReorderService.instance.isReorderMode) {
      ReorderService.instance.toggleReorderMode();
    }
    if (!mounted) {
      _logger.fine(
        'Skipping workout completion navigation after reorder cleanup',
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WorkoutCompletionScreen(session: _currentSession),
      ),
    );

    _logger.fine(
      'Returned from workout completion flow for session ${_currentSession.id}',
    );
  }
}
