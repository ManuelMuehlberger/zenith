import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/workouts/shelves.dart';

WorkoutPlan _plan(String id, [String? folderId]) => WorkoutPlan(
  id: id,
  name: id,
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  folderId: folderId,
);

final _plans = [_plan('a'), _plan('b'), _plan('c'), _plan('x', 'f')];
const _folders = [
  PlanFolder(id: 'f', name: 'F'),
  PlanFolder(id: 'g', name: 'G'),
];

String _text(Shelves shelves) => [
  shelves.loose.map((plan) => plan.id).join(),
  for (final (:folder, :plans) in shelves.folders)
    '${folder.id}:${plans.map((plan) => plan.id).join()}',
].join(' ');

String _after(Move move) => _text(shelvesOf(_plans, _folders, move));

void main() {
  test('it lists the loose ones and those of each folder', () {
    expect(_text(shelvesOf(_plans, _folders)), 'abc f:x g:');
    // One whose folder is gone is loose.
    expect(_text(shelvesOf([_plan('a', 'gone')], const [])), 'a');
  });

  test('a move that is not stored yet shows already', () {
    expect(_after(const PlanMove('c', 'a')), 'cab f:x g:');
    expect(_after(const PlanMove('a', null)), 'bca f:x g:');
    expect(_after(const PlanMove('a', 'x', folderId: 'f')), 'bc f:ax g:');
    expect(_after(const PlanMove('x', null, folderId: 'g')), 'abc f: g:x');
    expect(_after(const PlanMove('x', 'b')), 'axbc f: g:');
    expect(_after(const FolderMove('g', 'f')), 'abc g: f:x');
    expect(_after(const FolderMove('f', null)), 'abc g: f:x');
  });

  test('once it is stored it changes nothing', () {
    final stored = [_plan('b'), _plan('c'), _plan('a', 'f'), _plan('x', 'f')];
    const move = PlanMove('a', 'x', folderId: 'f');
    expect(_text(shelvesOf(stored, _folders, move)), 'bc f:ax g:');
  });

  test('what is gone meanwhile is not moved', () {
    expect(_after(const PlanMove('gone', 'a')), 'abc f:x g:');
    expect(_after(const PlanMove('a', null, folderId: 'gone')), 'bca f:x g:');
    expect(_after(const FolderMove('gone', 'f')), 'abc f:x g:');
  });
}
