import 'package:aurora_music/core/models.dart';
import 'package:aurora_music/core/settings.dart';
import 'package:aurora_music/sources/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('new catalog tracks use metadata playback resolution', () {
    for (final id in ['dg:1:1', 'adb:2', 'lfm:song_artist']) {
      expect(TrackKeys.kindOf(id), SourceKind.meta);
    }
  });

  test('dedupeAlbums keeps distinct artists for same title', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    final catalog = Catalog(settings);
    final items = [
      CatalogItem(kind: ItemKind.album, id: 'dz:1', title: 'Home', subtitle: 'First'),
      CatalogItem(kind: ItemKind.album, id: 'dz:2', title: 'Home', subtitle: 'Second'),
      CatalogItem(kind: ItemKind.album, id: 'dz:3', title: 'Home', subtitle: 'First'),
    ];
    final result = catalog.dedupeAlbumsForTest(items);
    expect(result.length, 2);
    expect(result.map((a) => a.subtitle).toSet(), {'First', 'Second'});
  });

  test('dedupeArtists keeps distinct names', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    final catalog = Catalog(settings);
    final items = [
      CatalogItem(kind: ItemKind.artist, id: 'dz:1', title: 'Example'),
      CatalogItem(kind: ItemKind.artist, id: 'dz:2', title: 'Example'),
      CatalogItem(kind: ItemKind.artist, id: 'dz:3', title: 'Different'),
    ];
    final result = catalog.dedupeArtistsForTest(items);
    expect(result.length, 2);
    expect(result.map((a) => a.title).toSet(), {'Example', 'Different'});
  });

  test('dedupeArtists rejects empty titles', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    final catalog = Catalog(settings);
    final items = [
      CatalogItem(kind: ItemKind.artist, id: 'dz:1', title: 'Example'),
      CatalogItem(kind: ItemKind.artist, id: 'dz:2', title: ''),
      CatalogItem(kind: ItemKind.artist, id: 'dz:3', title: '   '),
    ];
    final result = catalog.dedupeArtistsForTest(items);
    expect(result.length, 1);
    expect(result.first.title, 'Example');
  });

  test('dedupeAlbums rejects empty titles', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    final catalog = Catalog(settings);
    final items = [
      CatalogItem(kind: ItemKind.album, id: 'dz:1', title: 'Home', subtitle: 'First'),
      CatalogItem(kind: ItemKind.album, id: 'dz:2', title: '', subtitle: 'Second'),
      CatalogItem(kind: ItemKind.album, id: 'dz:3', title: '   ', subtitle: 'Third'),
    ];
    final result = catalog.dedupeAlbumsForTest(items);
    expect(result.length, 1);
    expect(result.first.title, 'Home');
  });
}
