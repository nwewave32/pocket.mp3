import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:pocket_mp3/app/library_controller.dart';
import 'package:pocket_mp3/library/mp3_library.dart';

class _StuckFileLibrary extends Mp3Library {
  _StuckFileLibrary(Directory docs, this.stuck) : super(directory: () async => docs);

  final String stuck;

  @override
  Future<void> delete(String path) async {
    if (p.basename(path) == stuck) throw const FileSystemException('busy');
    await super.delete(path);
  }
}

/// F5: hide, undo and commit.
void main() {
  late Directory docs;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('delete_test');
    for (final n in ['A', 'B', 'C']) {
      File(p.join(docs.path, '$n.mp3')).writeAsStringSync('ID3');
    }
  });
  tearDown(() => docs.deleteSync(recursive: true));

  List<String> titles(LibraryController c) => [for (final t in c.tracks) t.title];

  test('a file that cannot be deleted is listed again; the others go', () async {
    final failed = <int>[];
    final deleted = <String>[];
    final c = LibraryController(
      _StuckFileLibrary(docs, 'A.mp3'),
      onDeleted: (paths) => deleted.addAll(paths.map(p.basename)),
      onDeleteFailed: failed.add,
    );
    await c.refresh();
    final batch = c.hide(c.tracks.take(2));
    expect(titles(c), ['C']);

    await c.commitDelete(batch);
    expect(titles(c), ['A', 'C']);
    expect(failed, [1]);
    expect(deleted, ['B.mp3']);
    c.dispose();
  });

  test('a late undo or commit of an older delete leaves the newer one alone', () async {
    final c = LibraryController(Mp3Library(directory: () async => docs));
    await c.refresh();
    final first = c.hide([c.tracks[0]]);
    final second = c.hide([c.tracks[0]]);
    expect(titles(c), ['C']);

    c.undoDelete(first);
    await c.commitDelete(first);
    expect(titles(c), ['C']);
    expect(File(p.join(docs.path, 'B.mp3')).existsSync(), isTrue);

    c.undoDelete(second);
    expect(titles(c), contains('B'));
    await c.commitDelete(second);
    expect(File(p.join(docs.path, 'B.mp3')).existsSync(), isTrue);
    await pumpEventQueue();
    c.dispose();
  });

  test('an import first removes deleted files, so their names are free', () async {
    final source = Directory.systemTemp.createTempSync('source');
    addTearDown(() => source.deleteSync(recursive: true));
    final again = File(p.join(source.path, 'A.mp3'))..writeAsStringSync('ID3 new');
    final c = LibraryController(
        Mp3Library(directory: () async => docs, picker: () async => [again.path]));
    await c.refresh();
    c.hide([c.tracks[0]]);
    await c.import();
    expect(titles(c), ['A', 'B', 'C']);
    expect(File(p.join(docs.path, 'A.mp3')).readAsStringSync(), 'ID3 new');
    c.dispose();
  });
}
