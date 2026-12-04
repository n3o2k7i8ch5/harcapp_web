import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:harcapp_web/idb.dart';
import 'package:idb_shim/idb_client_memory.dart';
import 'package:idb_shim/idb_shim.dart';

void main(){

  late Database db;

  setUp(() async {
    IDB.resetHandOver();
    db = await IDB.open(newIdbFactoryMemory());
  });

  tearDown(IDB.resetHandOver);

  test('Przed oddaniem bazy dopisuje czekające zapisy, potem zamyka i wczytuje od nowa', () async {
    final List<String> order = [];
    IDB.saveBeforeHandOver(() async {
      final Transaction txn = db.transaction(IDB.storeNameKonspektDraft, idbModeReadWrite);
      await txn.objectStore(IDB.storeNameKonspektDraft).put('szkic', IDB.konspektDraftKey);
      await txn.completed;
      order.add('zapis');
    });

    await IDB.handOver(_ClosingSpy(db, order), reload: () => order.add('od nowa'));

    expect(order, ['zapis', 'zamknięcie', 'od nowa']);
  });

  test('Wypisany zapis nie jest już kończony', () async {
    bool called = false;
    final stop = IDB.saveBeforeHandOver(() async => called = true);
    stop();

    await IDB.handOver(db, reload: (){});

    expect(called, isFalse);
  });

  test('Zapis, który nie kończy się w porę, nie trzyma bazy', () async {
    IDB.saveBeforeHandOver(() => Completer<void>().future);
    final Stopwatch watch = Stopwatch()..start();
    bool reloaded = false;

    await IDB.handOver(db, reload: () => reloaded = true);

    expect(reloaded, isTrue);
    expect(watch.elapsed, greaterThanOrEqualTo(IDB.handOverSavesTimeout));
  });

  test('Oddaje bazę tylko raz', () async {
    int reloads = 0;
    await IDB.handOver(db, reload: () => reloads++);
    await IDB.handOver(db, reload: () => reloads++);
    expect(reloads, 1);
  });

}

/// Baza, która odnotowuje zamknięcie.
class _ClosingSpy implements Database{
  final Database inner;
  final List<String> log;
  _ClosingSpy(this.inner, this.log);

  @override
  void close(){
    log.add('zamknięcie');
    inner.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
