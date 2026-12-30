// The words people use in place of the names in the list.

/// Short forms. They stand for the words of a name, so that "db rdl" finds the
/// one with dumbbells first.
// policy: allow-public-api read by the search, tested on its own.
const shortForms = {
  'rdl': 'romanian deadlift',
  'rdls': 'romanian deadlift',
  'sldl': 'stiff-legged deadlift',
  'dl': 'deadlift',
  'ohp': 'overhead press',
  'bp': 'bench press',
  'cgbp': 'close-grip bench press',
  'bss': 'bulgarian split squat',
  'ghr': 'glute ham raise',
  'ghd': 'glute ham raise',
  'mu': 'muscle-up',
  'hspu': 'handstand push-up',
  'bb': 'barbell',
  'db': 'dumbbell',
  'kb': 'kettlebell',
  'bw': 'bodyweight',
  'abs': 'core',
  'lats': 'back',
  'delts': 'shoulders',
  'pecs': 'chest',
  'hammies': 'hamstrings',
};

/// Other names of single exercises, by slug.
// policy: allow-public-api read by the search, tested on its own.
const otherNames = {
  'overhead-press': 'military press, strict press, shoulder press',
  'seated-barbell-overhead-press': 'military press, shoulder press',
  'squat': 'back squat, barbell squat',
  'barbell-row': 'bent over row',
  'dumbbell-row': 'bent over row, one arm row',
  'inverted-row': 'australian pull-up, body row',
  'ring-row': 'trx row',
  'barbell-lying-triceps-extension': 'skull crusher, skullcrusher',
  'dumbbell-lying-triceps-extension': 'skull crusher, skullcrusher',
  'barbell-standing-triceps-extension': 'french press',
  'dumbbell-standing-triceps-extension': 'french press',
  'tricep-pushdown-with-rope': 'pressdown',
  'tricep-pushdown-with-bar': 'pressdown',
  'bar-dip': 'parallel bar dip, chest dip, tricep dip',
  'pec-deck': 'butterfly, chest fly, pec fly',
  'machine-chest-fly': 'butterfly, pec fly',
  'standing-cable-chest-fly': 'cable crossover, pec fly',
  'dumbbell-chest-fly': 'pec fly',
  'reverse-machine-fly': 'rear delt fly, reverse butterfly',
  'reverse-cable-flyes': 'rear delt fly',
  'reverse-dumbbell-flyes': 'rear delt fly',
  'dumbbell-lateral-raise': 'side raise',
  'cable-lateral-raise': 'side raise',
  'machine-lateral-raise': 'side raise',
  'dumbbell-chest-press': 'dumbbell bench press',
  'incline-dumbbell-press': 'incline dumbbell bench press',
  'back-extension': 'hyperextension',
  'kneeling-ab-wheel-roll-out': 'ab roller, rollout',
  'core-twist': 'russian twist',
  'farmers-walk': 'farmer carry, loaded carry',
  'bar-hang': 'dead hang',
  'trap-bar-deadlift-with-high-handles': 'hex bar',
  'trap-bar-deadlift-with-low-handles': 'hex bar',
  'nordic-hamstring-eccentric': 'nordic curl',
  'machine-glute-kickbacks': 'donkey kick',
  'hip-abduction-machine': 'abductor, outer thigh',
  'hip-adduction-machine': 'adductor, inner thigh',
  'machine-bicep-curl': 'preacher machine',
  'stationary-bike': 'cycling, spinning, exercise bike',
  'rowing-machine': 'rower, ergometer',
};

/// What a typed [word] stands for, itself unless it is a short form.
// policy: allow-public-api read by the search, tested on its own.
String fullFormOf(String word) => shortForms[word] ?? word;

/// The other names of the exercise with this [slug], empty without any.
// policy: allow-public-api read by the search, tested on its own.
String otherNamesOf(String slug) => otherNames[slug] ?? '';
