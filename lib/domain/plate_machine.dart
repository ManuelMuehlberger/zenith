/// The machines for plates that have a model of their own. Every other one is
/// an [arm].
// policy: allow-public-api part of the domain of the weight pickers
enum PlateMachine { arm, legPress, hackSquat, calfRaise, smith, floorBar }

/// The model for the exercise with this id, an [PlateMachine.arm] where there
/// is none for it.
///
/// A [PlateMachine.floorBar] is a barbell with one end in a holder on the
/// floor: it takes plates on the other end only.
PlateMachine plateMachineOf(String exerciseId) => switch (exerciseId) {
  'leg-press' => PlateMachine.legPress,
  'hack-squat-machine' => PlateMachine.hackSquat,
  'seated-calf-raise' => PlateMachine.calfRaise,
  't-bar-row' ||
  'landmine-press' ||
  'one-arm-landmine-press' ||
  'landmine-squat' ||
  'landmine-hack-squat' => PlateMachine.floorBar,
  final id when id.contains('smith-machine') => PlateMachine.smith,
  _ => PlateMachine.arm,
};
