import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:harcapp_core/harcthought/articles/model/article_source.dart';
import 'package:harcapp_core/logger.dart';
import 'package:harcapp_web/common/reload_page.dart';
import 'package:idb_shim/idb_browser.dart';

class IDB{

  static const String dbName = 'articleDB.db';
  static String storeNameContent(ArticleSource source) => "content_${source.name}";
  static String storeNameBigCover(ArticleSource source) => "cover_big_${source.name}";
  static String storeNameSmallCover(ArticleSource source) => "cover_small_${source.name}";
  static String storeNameCoverImageUrl(ArticleSource source) => "cover_url_${source.name}";
  static String storeNameNewestSeenLocalId(ArticleSource source) => "newestLocalId_${source.name}";
  static String storeNameOldestSeenLocalId(ArticleSource source) => "oldestLocalId_${source.name}";
  static String storeNameIsAllHistoryLoaded(ArticleSource source) => "isAllHistoryLoaded_${source.name}";
  static const String storeNameKonspektDraft = 'konspekt_draft';
  static const String storeNameWorkshopSongs = 'workshop_songs';
  static const String newestSeenLocalIdKey = 'newestSeenLocalId';
  static const String oldestSeenLocalIdKey = 'oldestSeenLocalId';
  static const String isAllHistoryLoadedKey = 'isAllHistoryLoaded';
  static const String konspektDraftKey = 'draft';

  static late Database database;

  /// Po jakim czasie blokady pokazać, że baza jest zajęta. Krótka blokada
  /// to zwykle inna karta, która właśnie dopisuje swoje i oddaje bazę
  /// ([handOver]) — wtedy nie ma czego pokazywać.
  static const Duration blockedNoticeDelay = Duration(milliseconds: 1500);

  /// Ile najwyżej czekamy na zapisy, zanim oddamy bazę nowszej wersji.
  static const Duration handOverSavesTimeout = Duration(seconds: 3);

  /// Otwiera bazę strony. Gdy inna karta trzyma ją w starszej wersji, otwarcie
  /// czeka, aż ją puści; jeśli trwa to dłużej niż [blockedNoticeDelay], woła
  /// [onBlocked] (żeby nie było pustej strony).
  ///
  /// Gdy potem nowsza wersja strony w innej karcie zechce bazę zaktualizować,
  /// ta karta ją oddaje i wczytuje się od nowa ([handOver]).
  static Future<void> init({void Function()? onBlocked}) async {
    Timer? blockedNotice;
    try {
      database = await open(
        idbFactoryBrowser,
        onBlocked: (_){
          logger.w('Baza w przeglądarce zajęta przez inną kartę — czekam, aż ją zwolni.');
          if(onBlocked != null) blockedNotice ??= Timer(blockedNoticeDelay, onBlocked);
        },
      );
    } finally {
      blockedNotice?.cancel();
    }
    final Database db = database;
    db.onVersionChange.listen((_) => handOver(db, reload: reloadPage));
  }

  /// Zapisy, które [handOver] kończy, zanim odda bazę. Każdy zwraca, kiedy
  /// skończył.
  static final Set<Future<void> Function()> _beforeHandOver = {};

  /// Dopisuje [save] do zapisów kończonych przed oddaniem bazy. Zwraca
  /// funkcję, która go wypisuje.
  static void Function() saveBeforeHandOver(Future<void> Function() save){
    _beforeHandOver.add(save);
    return () => _beforeHandOver.remove(save);
  }

  static bool _handingOver = false;

  /// Oddaje [db] nowszej wersji strony otwartej w innej karcie: kończy
  /// czekające zapisy (najwyżej [handOverSavesTimeout]), zamyka bazę i [reload]
  /// — strona wczytuje się od nowa, już w nowej wersji. Bez tego nowa karta
  /// czekałaby na bazę, dopóki ta jest otwarta.
  @visibleForTesting
  static Future<void> handOver(Database db, {required void Function() reload}) async {
    if(_handingOver) return;
    _handingOver = true;
    logger.i('Nowsza wersja strony w innej karcie — oddaję bazę i wczytuję stronę od nowa.');
    try {
      await Future.wait([for (Future<void> Function() save in _beforeHandOver.toList()) save()])
          .timeout(handOverSavesTimeout);
    } catch(e, s){
      logger.w('Nie wszystko zdążyło się zapisać przed oddaniem bazy: $e', stackTrace: s);
    }
    db.close();
    reload();
  }

  @visibleForTesting
  static void resetHandOver(){
    _handingOver = false;
    _beforeHandOver.clear();
  }

  /// Opens [dbName] from [idbFactory], creating or upgrading its stores.
  /// Tests pass an in-memory factory (`newIdbFactoryMemory()`).
  static Future<Database> open(IdbFactory idbFactory, {OnBlockedFunction? onBlocked}) =>
    idbFactory.open(
        dbName,
        version: 4,
        onBlocked: onBlocked,
        onUpgradeNeeded: (VersionChangeEvent event) {
          Database db = event.database;
          int oldVersion = event.oldVersion;

          if (oldVersion < 1) {
            for (ArticleSource source in ArticleSource.values){
              db.createObjectStore(storeNameContent(source), autoIncrement: true);
              db.createObjectStore(storeNameBigCover(source), autoIncrement: true);
              db.createObjectStore(storeNameSmallCover(source), autoIncrement: true);
              db.createObjectStore(storeNameNewestSeenLocalId(source), autoIncrement: true);
              db.createObjectStore(storeNameOldestSeenLocalId(source), autoIncrement: true);
              db.createObjectStore(storeNameIsAllHistoryLoaded(source), autoIncrement: true);
            }
          }

          if (oldVersion < 2) {
            db.createObjectStore(storeNameKonspektDraft, autoIncrement: true);
          }

          if (oldVersion < 3) {
            for (ArticleSource source in ArticleSource.values) {
              db.createObjectStore(storeNameCoverImageUrl(source), autoIncrement: true);
            }
          }

          // Song workshop: one record per song, keyed by its workspace key.
          if (oldVersion < 4) {
            db.createObjectStore(storeNameWorkshopSongs);
          }
        }
    );

  static Future<Object> _put((String storeName, String key, dynamic value) args) async {
    var (storeName, key, value) = args;
    Transaction txn = database.transaction(storeName, "readwrite");
    ObjectStore store = txn.objectStore(storeName);
    Object result = await store.put(value, key);
    await txn.completed;
    return result;
  }

  static Future<Object> put(String storeName, String key, dynamic value) =>
      compute(_put, (storeName, key, value));

  static Future<void> _putAll((String storeName, Map<String, dynamic> data) args) async {
    var (storeName, data) = args;
    Transaction txn = database.transaction(storeName, "readwrite");
    ObjectStore store = txn.objectStore(storeName);
    for(String key in data.keys)
      await store.put(data[key], key);
    await txn.completed;
  }

  static Future<void> putAll(String storeName, Map<String, dynamic> data) =>
    compute(_putAll, (storeName, data));

  static Future<dynamic> _get((String storeName, String key) args) async {
    var (storeName, key) = args;
    Transaction txn = database.transaction(storeName, "readonly");
    ObjectStore store = txn.objectStore(storeName);
    Object? value = await store.getObject(key);
    await txn.completed;
    return value;
  }

  static Future<dynamic> get(String storeName, String key) =>
    compute(_get, (storeName, key));

  static Future<List<dynamic>> _getAllKeys(String storeName) async {
    Transaction txn = database.transaction(storeName, "readonly");
    ObjectStore store = txn.objectStore(storeName);
    List<Object> values = await store.getAllKeys();
    await txn.completed;
    return values;
  }

  static Future<List<dynamic>> getAllKeys(String storeName) async {
    return await compute(_getAllKeys, storeName);
  }

  // ---

  static Future<void> putAllContent(ArticleSource source, Map<String, dynamic> data) => putAll(storeNameContent(source), data);

  static Future<void> putContent(ArticleSource source, String key, dynamic value) => put(storeNameContent(source), key, value);
  static Future<dynamic> getContent(ArticleSource source, String key) => get(storeNameContent(source), key);
  static Future<List<String>> getAllContentKeys(ArticleSource source) async => (await getAllKeys(storeNameContent(source))).cast<String>();

  static Future<Object> putBigCover(ArticleSource source, String key, Uint8List value) => put(storeNameBigCover(source), key, value);
  static Future<Uint8List?> getBigCover(ArticleSource source, String key) async => (await get(storeNameBigCover(source), key)) as Uint8List?;

  static Future<Object> putSmallCover(ArticleSource source, String key, Uint8List value) => put(storeNameSmallCover(source), key, value);
  static Future<Uint8List?> getSmallCover(ArticleSource source, String key) async => (await get(storeNameSmallCover(source), key)) as Uint8List?;

  static Future<Object> putCover(ArticleSource source, String key, Uint8List value, bool big) =>
      big ? putBigCover(source, key, value) : putSmallCover(source, key, value);
  static Future<Uint8List?> getCover(ArticleSource source, String key, bool big) async =>
      big ? getBigCover(source, key) : getSmallCover(source, key);

  static Future<Object> putCoverImageUrl(ArticleSource source, String key, String url) =>
      put(storeNameCoverImageUrl(source), key, url);
  static Future<String?> getCoverImageUrl(ArticleSource source, String key) async =>
      (await get(storeNameCoverImageUrl(source), key)) as String?;

  static Future<Object> putNewestSeenLocalId(ArticleSource source, String value) => put(storeNameNewestSeenLocalId(source), newestSeenLocalIdKey, value);
  static Future<String?> getNewestSeenLocalId(ArticleSource source) async => (await get(storeNameNewestSeenLocalId(source), newestSeenLocalIdKey)) as String?;

  static Future<Object> putOldestSeenLocalId(ArticleSource source, String value) => put(storeNameOldestSeenLocalId(source), oldestSeenLocalIdKey, value);
  static Future<String?> getOldestSeenLocalId(ArticleSource source) async => (await get(storeNameOldestSeenLocalId(source), oldestSeenLocalIdKey)) as String?;

  static Future<Object> saveIsAllHistoryLoaded(ArticleSource source, bool value) => put(storeNameIsAllHistoryLoaded(source), isAllHistoryLoadedKey, value);
  static Future<bool> getIsAllHistoryLoaded(ArticleSource source) async => (await get(storeNameIsAllHistoryLoaded(source), isAllHistoryLoadedKey)) as bool? ?? false;

  // Konspekt draft
  static Future<Object> saveKonspektDraft(Uint8List bytes) => put(storeNameKonspektDraft, konspektDraftKey, bytes);
  static Future<Uint8List?> getKonspektDraft() async => (await get(storeNameKonspektDraft, konspektDraftKey)) as Uint8List?;
  static Future<void> clearKonspektDraft() async {
    Transaction txn = database.transaction(storeNameKonspektDraft, "readwrite");
    ObjectStore store = txn.objectStore(storeNameKonspektDraft);
    await store.delete(konspektDraftKey);
    await txn.completed;
  }
}