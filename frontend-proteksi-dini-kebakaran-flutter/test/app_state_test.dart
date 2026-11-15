import 'package:flutter_test/flutter_test.dart';
import 'package:proteksi_dini_kebakaran/data/app_state.dart';
import 'package:proteksi_dini_kebakaran/models/models.dart';

void main() {
  test('state awal belum memiliki pengguna aktif', () {
    final state = AppState();
    expect(state.role, isNull);
    expect(state.loggedIn, isFalse);
    expect(state.isAdmin, isFalse);
    state.dispose();
  });

  test('guest tidak dianggap sebagai pengguna terdaftar', () {
    final state = AppState()..guest();
    expect(state.role, UserRole.guest);
    expect(state.loggedIn, isFalse);
    expect(state.isGuest, isTrue);
    state.dispose();
  });

  test('snapshot awal tidak menampilkan nilai sensor palsu', () {
    final state = AppState();
    expect(state.snapshot.condition, Condition.offline);
    expect(state.snapshot.smoke, isNull);
    expect(state.snapshot.temperature, isNull);
    expect(state.snapshot.flame, isNull);
    state.dispose();
  });
}
