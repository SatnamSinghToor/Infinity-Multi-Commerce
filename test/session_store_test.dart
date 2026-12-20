// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Automated tests for session store test.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSecureStorage implements FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = invocation.namedArguments[#key] as String?;
    if (invocation.memberName == #read) {
      return Future<String?>.value(values[key]);
    }
    if (invocation.memberName == #write) {
      final value = invocation.namedArguments[#value] as String?;
      if (value == null) {
        values.remove(key);
      } else {
        values[key!] = value;
      }
      return Future<void>.value();
    }
    if (invocation.memberName == #delete) {
      values.remove(key);
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeSecureStorage secure;
  late SessionStore store;

  setUp(() {
    secure = _FakeSecureStorage();
    SharedPreferences.setMockInitialValues({});
    store = SessionStore(secure: secure);
  });

  test('reads null when nothing is stored anywhere', () async {
    expect(await store.read(), isNull);
  });

  test('round-trips through secure storage and never touches prefs', () async {
    await store.write('{"access_token":"a","refresh_token":"r"}');
    expect(await store.read(), '{"access_token":"a","refresh_token":"r"}');
    expect(secure.values, containsPair(SessionStore.key, contains('"r"')));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(SessionStore.key), isFalse);
  });

  test('moves a pre-upgrade session out of prefs on first read', () async {
    SharedPreferences.setMockInitialValues({SessionStore.key: 'legacy'});
    store = SessionStore(secure: secure);

    expect(await store.read(), 'legacy');
    expect(secure.values[SessionStore.key], 'legacy');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(SessionStore.key), isFalse);

    expect(await store.read(), 'legacy');
  });

  test('clear removes both copies', () async {
    SharedPreferences.setMockInitialValues({SessionStore.key: 'legacy'});
    store = SessionStore(secure: secure);
    await store.write('fresh');

    await store.clear();

    expect(secure.values, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(SessionStore.key), isFalse);
    expect(await store.read(), isNull);
  });
}
