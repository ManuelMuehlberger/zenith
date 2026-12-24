import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../domain/exercise.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/surfaces.dart';
import 'exercise_menu.dart';
import 'info_cards.dart';
import 'info_header.dart';
import 'muscle_card.dart';
import 'results_card.dart';

/// Muscles, own results and steps of one exercise.
class ExerciseInfoPage extends StatelessWidget {
  const ExerciseInfoPage({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final stores = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        stores.exercises,
        stores.history,
        stores.profile,
      ]),
      builder: (context, _) {
        final exercise = stores.exercises.byId(id);
        // Deleted: the page is about to be left.
        if (exercise == null) {
          return const ZPage(
            header: InfoHeader(name: ''),
            children: [],
          );
        }
        return ZPage(
          header: InfoHeader(
            name: exercise.name,
            trailing: exercise.isOwn
                ? ZIconButton(
                    ZIcon.moreHorizontal,
                    label: 'More options',
                    onPressed: () => showExerciseMenu(context, exercise),
                  )
                : null,
          ),
          children: _cards(context, stores, exercise),
        );
      },
    );
  }

  List<Widget> _cards(
    BuildContext context,
    AppStores stores,
    ExerciseInfo exercise,
  ) {
    final profile = stores.profile.profile;
    final results = resultsOf(
      exercise,
      stores.history.workouts,
      profile?.unit ?? WeightUnit.kg,
    );
    final cardio = exercise.kind == ExerciseKind.cardio;
    return [
      if (exercise.imagePath case final path?) PictureCard(path),
      if (exercise.main case final main? when !cardio)
        MuscleCard(
          main: main,
          helpers: exercise.helpers,
          shape: profile?.figure ?? FigureShape.female,
        ),
      if (results != null)
        ResultsCard(
          results: results,
          // There is no progress page for cardio.
          onTap: cardio
              ? null
              : () => Routes.exerciseProgress(context, exercise.id),
        ),
      if (exercise.steps.isNotEmpty) StepsCard(exercise.steps),
      if (exercise.note.isNotEmpty) NoteCard(exercise.note),
    ];
  }
}
