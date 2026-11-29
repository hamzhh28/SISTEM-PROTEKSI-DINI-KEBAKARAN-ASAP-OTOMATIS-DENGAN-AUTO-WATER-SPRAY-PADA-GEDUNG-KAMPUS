import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class AppState extends ChangeNotifier {
  UserRole? role;
  Condition condition = Condition.offline;
  int tab = 0;
  bool popupShown = false;
  String notificationFilter = 'Semua';
  String displayName = '';
  String email = '';
  String? currentUserId;
  List<ManagedUser> users = [];
  bool authReady = false;
  bool authBusy = false;
  bool usersBusy = false;
  String? authError;
  String? userManagementError;

  NodeSnapshot? _liveSnapshot;
  List<AlertEvent>? _liveEvents;
  String? backendError;
  String? notificationError;

  // Memeriksa apakah daftar notifikasi sudah dimuat.
  bool get notificationsLoaded => _liveEvents != null;

  Timer? _pollingTimer;
  bool _syncing = false;

  NodeSnapshot get snapshot => _liveSnapshot ?? const NodeSnapshot(
        condition: Condition.offline,
        smoke: null,
        temperature: null,
        flame: null,
        buzzer: null,
        relayConnected: null,
        spray: null,
        lastSeen: '-',
      );

  List<AlertEvent> get events {
    final source = _liveEvents ?? <AlertEvent>[];
    return source
        .where((e) =>
            notificationFilter == 'Semua' ||
            e.condition.chipLabel == notificationFilter)
        .toList();
  }

  bool get isAdmin => role == UserRole.admin;
  bool get isGuest => role == UserRole.guest;
  bool get loggedIn => role == UserRole.admin || role == UserRole.laboran;

  Future<void> initializeAuth() async {
    if (authReady) return;

    try {
      if (AuthService.currentSession != null) {
        final account = await AuthService.fetchMyProfile();
        _applyAccount(account);
        startPolling();
      }
    } catch (_) {
      await AuthService.signOut();
      _resetIdentity();
    } finally {
      authReady = true;
      notifyListeners();
    }
  }

  Future<String?> loginWithCredentials(String emailValue, String password) async {
    if (authBusy) return null;
    authBusy = true;
    authError = null;
    notifyListeners();

    try {
      final account = await AuthService.signIn(
        email: emailValue,
        password: password,
      );
      _applyAccount(account);
      startPolling();
      return null;
    } catch (e) {
      await AuthService.signOut();
      final message = _cleanError(e);
      authError = message;
      return message;
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  void _applyAccount(ManagedUser account) {
    role = account.role;
    currentUserId = account.id;
    displayName = account.name;
    email = account.email;
    tab = 0;
    condition = Condition.offline;
    popupShown = false;
  }

  void guest() {
    role = UserRole.guest;
    currentUserId = null;
    displayName = '';
    email = '';
    tab = 0;
    condition = Condition.offline;
    popupShown = false;
    startPolling();
    notifyListeners();
  }

  Future<void> logout() async {
    stopPolling();
    if (loggedIn) {
      try {
        await AuthService.signOut();
      } catch (_) {}
    }
    _resetIdentity();
    notifyListeners();
  }

  void _resetIdentity() {
    role = null;
    currentUserId = null;
    displayName = '';
    email = '';
    users = [];
    tab = 0;
    condition = Condition.offline;
    popupShown = false;
    authError = null;
    userManagementError = null;
  }

  void startPolling() {
    _pollingTimer?.cancel();
    syncFromBackend();
    _pollingTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => syncFromBackend(),
    );
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> syncFromBackend() async {
    if (_syncing) return;
    _syncing = true;

    try {
      final latest = await ApiService.fetchLatestSnapshot();

      if (latest != null) {
        final prevCondition = condition;
        _liveSnapshot = latest;
        condition = latest.condition;
        if (prevCondition != latest.condition &&
            (latest.condition == Condition.warning ||
                latest.condition == Condition.danger)) {
          popupShown = false;
        }
      }

      // Memuat notifikasi tanpa mengganggu monitoring sensor
      // apabila pengambilan notifikasi gagal.
      try {
        _liveEvents = await ApiService.fetchWarnings();
        notificationError = null;
      } catch (_) {
        notificationError = 'Gagal memuat notifikasi.';
      }

      backendError = null;
      notifyListeners();
    } catch (e) {
      backendError = 'Gagal terhubung ke server';
      final previous = _liveSnapshot;
      _liveSnapshot = NodeSnapshot(
        condition: Condition.offline,
        smoke: null,
        temperature: null,
        flame: null,
        buzzer: null,
        relayConnected: null,
        spray: null,
        lastSeen: previous?.lastSeen ?? '-',
        nodeId: previous?.nodeId ?? 'NODE-01',
        location: previous?.location ?? 'Lab STI 801',
      );
      condition = Condition.offline;
      notifyListeners();
    } finally {
      _syncing = false;
    }
  }

  Future<String?> loadUsers() async {
    if (!isAdmin) return 'Akses hanya tersedia untuk Administrator.';
    usersBusy = true;
    userManagementError = null;
    notifyListeners();
    try {
      users = await AuthService.fetchUsers();
      return null;
    } catch (e) {
      final message = _cleanError(e);
      userManagementError = message;
      return message;
    } finally {
      usersBusy = false;
      notifyListeners();
    }
  }

  Future<String?> addUser({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required bool active,
  }) async {
    try {
      final created = await AuthService.createUser(
        name: name,
        email: email,
        password: password,
        role: role,
        active: active,
      );
      users = [...users, created];
      notifyListeners();
      return null;
    } catch (e) {
      return _cleanError(e);
    }
  }

  Future<String?> editUser(ManagedUser user) async {
    try {
      final updated = await AuthService.updateUser(user);
      users = users.map((u) => u.id == updated.id ? updated : u).toList();

      if (updated.id == currentUserId) {
        _applyAccount(updated);
      }

      notifyListeners();
      return null;
    } catch (e) {
      return _cleanError(e);
    }
  }

  Future<String?> removeUser(String id) async {
    if (id == currentUserId) {
      return 'Akun yang sedang digunakan tidak dapat dihapus.';
    }
    try {
      await AuthService.deleteUser(id);
      users = users.where((u) => u.id != id).toList();
      notifyListeners();
      return null;
    } catch (e) {
      return _cleanError(e);
    }
  }

  String _cleanError(Object error) {
    final text = error.toString();
    final lower = text.toLowerCase();

    if (lower.contains('failed to fetch') ||
        lower.contains('socketexception') ||
        lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('timeoutexception')) {
      return 'Backend belum aktif. Jalankan server terlebih dahulu.';
    }

    return text.startsWith('Exception: ') ? text.substring(11) : text;
  }

  void setTab(int index) {
    if (isGuest && index != 0) return;
    tab = index.clamp(0, 3);
    notifyListeners();
  }

  void markPopupShown() {
    popupShown = true;
    notifyListeners();
  }

  void setFilter(String filter) {
    notificationFilter = filter;
    notifyListeners();
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
