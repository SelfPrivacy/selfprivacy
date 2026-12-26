import 'dart:convert';
import 'dart:io';

Map<String, dynamic> loadJsonFixture(String relativePath) =>
    jsonDecode(File('test/fixtures/$relativePath').readAsStringSync())
        as Map<String, dynamic>;

Map<String, dynamic> loadJsonFixtureItem(
  String relativePath,
  String collectionKey,
) =>
    (loadJsonFixture(relativePath)[collectionKey] as List<dynamic>).single
        as Map<String, dynamic>;
