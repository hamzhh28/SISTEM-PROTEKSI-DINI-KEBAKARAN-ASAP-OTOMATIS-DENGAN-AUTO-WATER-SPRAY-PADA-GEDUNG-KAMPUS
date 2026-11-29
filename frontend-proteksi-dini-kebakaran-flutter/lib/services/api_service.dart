import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'backend_discovery.dart';

class ApiService {
  static const String _configuredBaseUrl =
  String.fromEnvironment('API_BASE_URL');

  static String _resolvedBaseUrl = '';

  static String get baseUrl {
    final configured = _normalizeBaseUrl(
      _configuredBaseUrl,
    );

    if (configured.isNotEmpty) {
      return configured;
    }

    if (_resolvedBaseUrl.isNotEmpty) {
      return _resolvedBaseUrl;
    }

    if (kIsWeb) {
      return 'http://localhost:3000';
    }

    throw Exception(
      'Backend belum ditemukan di jaringan lokal.',
    );
  }

  static Future<void> initializeBaseUrl() async {
    final configured = _normalizeBaseUrl(
      _configuredBaseUrl,
    );

    if (configured.isNotEmpty) {
      _resolvedBaseUrl = configured;
      return;
    }

    if (kIsWeb) {
      _resolvedBaseUrl = 'http://localhost:3000';
      return;
    }

    // Saat startup coba discovery.
    // Jika gagal, aplikasi tetap dapat dibuka dan discovery
    // akan dicoba lagi ketika API/login digunakan.
    try {
      await ensureBaseUrl(
        forceDiscovery: true,
      );
    } catch (_) {
      _resolvedBaseUrl = '';
    }
  }

  static Future<String> ensureBaseUrl({
    bool forceDiscovery = false,
  }) async {
    final configured = _normalizeBaseUrl(
      _configuredBaseUrl,
    );

    if (configured.isNotEmpty) {
      _resolvedBaseUrl = configured;
      return _resolvedBaseUrl;
    }

    if (kIsWeb) {
      _resolvedBaseUrl = 'http://localhost:3000';
      return _resolvedBaseUrl;
    }

    if (!forceDiscovery &&
        _resolvedBaseUrl.isNotEmpty) {
      return _resolvedBaseUrl;
    }

    final discovered =
    await BackendDiscovery.discover();

    if (discovered != null &&
        discovered.trim().isNotEmpty) {
      _resolvedBaseUrl =
          _normalizeBaseUrl(discovered);

      return _resolvedBaseUrl;
    }

    // Jika sebelumnya sudah pernah menemukan backend,
    // jangan buang alamat tersebut hanya karena satu
    // percobaan discovery berikutnya gagal.
    if (_resolvedBaseUrl.isNotEmpty) {
      return _resolvedBaseUrl;
    }

    throw Exception(
      'Backend tidak ditemukan di jaringan lokal. '
          'Pastikan HP dan laptop berada pada jaringan yang sama '
          'serta server Node.js sudah aktif.',
    );
  }

  static String _normalizeBaseUrl(
      String value,
      ) {
    final trimmed = value.trim();

    if (trimmed.isEmpty) {
      return '';
    }

    return trimmed.endsWith('/')
        ? trimmed.substring(
      0,
      trimmed.length - 1,
    )
        : trimmed;
  }

  static String? get _accessToken =>
      Supabase.instance.client.auth
          .currentSession?.accessToken;

  static Map<String, String> _headers({
    bool authenticated = false,
  }) {
    if (!authenticated) {
      return const {
        'Accept': 'application/json',
      };
    }

    final token = _accessToken;

    if (token == null || token.isEmpty) {
      throw Exception(
        'Sesi login tidak tersedia. Silakan login kembali.',
      );
    }

    return {
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Condition parseCondition(
      String? raw, {
        bool isNodeOnline = true,
      }) {
    if (!isNodeOnline) {
      return Condition.offline;
    }

    switch ((raw ?? '')
        .trim()
        .toUpperCase()) {
      case 'AMAN':
      case 'SAFE':
        return Condition.safe;

      case 'WASPADA':
      case 'WARNING':
        return Condition.warning;

      case 'BAHAYA':
      case 'DANGER':
        return Condition.danger;

      case 'OFFLINE':
      case 'TIDAK TERHUBUNG':
        return Condition.offline;

      default:
        return Condition.safe;
    }
  }

  static String _formatShortTime(
      String? iso,
      ) {
    if (iso == null || iso.isEmpty) {
      return 'Baru saja';
    }

    final dt =
    DateTime.tryParse(iso)?.toLocal();

    if (dt == null) {
      return iso;
    }

    final hh =
    dt.hour.toString().padLeft(2, '0');

    final mm =
    dt.minute.toString().padLeft(2, '0');

    final ss =
    dt.second.toString().padLeft(2, '0');

    return '$hh:$mm:$ss WIB';
  }

  static String _formatLongDate(
      String? iso,
      ) {
    if (iso == null || iso.isEmpty) {
      return '-';
    }

    final dt =
    DateTime.tryParse(iso)?.toLocal();

    if (dt == null) {
      return iso;
    }

    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    final hh =
    dt.hour.toString().padLeft(2, '0');

    final mm =
    dt.minute.toString().padLeft(2, '0');

    return '${dt.day} '
        '${bulan[dt.month - 1]} '
        '${dt.year}, '
        '$hh:$mm WIB';
  }

  static Future<NodeSnapshot?>
  _fetchPublicSnapshot() async {
    final apiBaseUrl =
    await ensureBaseUrl();

    final res = await http
        .get(
      Uri.parse(
        '$apiBaseUrl/api/public/status',
      ),
      headers: _headers(),
    )
        .timeout(
      const Duration(seconds: 4),
    );

    if (res.statusCode != 200) {
      return null;
    }

    final data =
    jsonDecode(res.body)
    as Map<String, dynamic>;

    final condition = parseCondition(
      data['condition_status']?.toString(),
    );

    return NodeSnapshot(
      condition: condition,

      smoke: condition == Condition.offline
          ? null
          : (data['smoke_value'] as num?)?.toInt(),

      temperature: condition == Condition.offline
          ? null
          : (data['temperature'] as num?)?.toDouble(),

      flame: condition == Condition.offline
          ? null
          : data['flame_status'] as bool?,

      buzzer: null,
      relayConnected: null,
      spray: null,
      lastSeen: _formatShortTime(
        data['timestamp']?.toString(),
      ),
      nodeId:
      (data['node_id'] ?? 'NODE-01')
          .toString(),
      location:
      (data['location_name'] ??
          'Lab STI 801')
          .toString(),
    );
  }

  /// Status koneksi node untuk Laboran dan Administrator.
  static Future<dynamic>
  fetchNodeStatus() async {
    final apiBaseUrl =
    await ensureBaseUrl();

    final res = await http
        .get(
      Uri.parse(
        '$apiBaseUrl/api/node/status',
      ),
      headers: _headers(
        authenticated: true,
      ),
    )
        .timeout(
      const Duration(seconds: 4),
    );

    if (res.statusCode == 200) {
      return jsonDecode(res.body)
      as Map<String, dynamic>;
    }

    if (res.statusCode == 401 ||
        res.statusCode == 403) {
      throw Exception(
        'Sesi login tidak valid atau akses ditolak.',
      );
    }

    return null;
  }

  /// Data monitoring sesuai hak akses pengguna.
  static Future<NodeSnapshot?>
  fetchLatestSnapshot() async {
    if (_accessToken == null ||
        _accessToken!.isEmpty) {
      return _fetchPublicSnapshot();
    }

    final apiBaseUrl =
    await ensureBaseUrl();

    final nodeStatus =
    await fetchNodeStatus();

    final connStr =
    (nodeStatus?['connection_status'] ??
        'ONLINE')
        .toString()
        .toUpperCase();

    final isOnline =
        connStr != 'OFFLINE';

    final res = await http
        .get(
      Uri.parse(
        '$apiBaseUrl/api/sensor/latest',
      ),
      headers: _headers(
        authenticated: true,
      ),
    )
        .timeout(
      const Duration(seconds: 4),
    );

    if (res.statusCode == 401 ||
        res.statusCode == 403) {
      throw Exception(
        'Sesi login tidak valid atau akses ditolak.',
      );
    }

    if (res.statusCode == 200) {
      final data =
      jsonDecode(res.body)
      as Map<String, dynamic>;

      final condition =
      parseCondition(
        data['condition_status']?.toString(),
        isNodeOnline: isOnline,
      );

      return NodeSnapshot(
        condition: condition,

        smoke: isOnline
            ? (data['smoke_value']
        as num?)
            ?.toInt()
            : null,

        temperature: isOnline
            ? (data['temperature']
        as num?)
            ?.toDouble()
            : null,

        flame: isOnline
            ? data['flame_status']
        as bool?
            : null,

        buzzer: isOnline
            ? data['alarm_status']
        as bool?
            : null,

        relayConnected: isOnline
            ? !(data['relay_status']
        as bool? ??
            false)
            : null,

        spray: isOnline
            ? data['water_spray_status']
        as bool?
            : null,

        lastSeen: _formatShortTime(
          (
              isOnline
                  ? data['timestamp']
                  : nodeStatus?['status_time']
          )?.toString(),
        ),

        nodeId: (
            data['node_id'] ??
                nodeStatus?['node_id'] ??
                'NODE-01'
        ).toString(),

        location: (
            nodeStatus?['location_name'] ??
                'Lab STI 801'
        ).toString(),
      );
    }

    if (!isOnline) {
      return NodeSnapshot(
        condition: Condition.offline,
        smoke: null,
        temperature: null,
        flame: null,
        buzzer: null,
        relayConnected: null,
        spray: null,

        lastSeen: _formatShortTime(
          nodeStatus?['status_time']
              ?.toString(),
        ),

        nodeId:
        (nodeStatus?['node_id'] ??
            'NODE-01')
            .toString(),

        location:
        (nodeStatus?['location_name'] ??
            'Lab STI 801')
            .toString(),
      );
    }

    return null;
  }

  /// Riwayat peringatan untuk seluruh aktor.
  static Future<List<AlertEvent>>
  fetchWarnings() async {
    final apiBaseUrl =
    await ensureBaseUrl();

    final res = await http
        .get(
      Uri.parse(
        '$apiBaseUrl/api/warnings',
      ),
      headers: _headers(),
    )
        .timeout(
      const Duration(seconds: 4),
    );

    if (res.statusCode != 200) {
      throw Exception('Gagal memuat notifikasi.');
    }

    final list =
    jsonDecode(res.body)
    as List<dynamic>;

    return list.asMap().entries.map(
          (entry) {
        final idx = entry.key;

        final item =
        entry.value
        as Map<String, dynamic>;

        final cond = parseCondition(
          item['event_status']?.toString(),
        );

        final desc =
        (item['description'] ??
            'Peringatan terdeteksi')
            .toString();

        final timeRaw =
        item['event_time']?.toString();

        return AlertEvent(
          id:
          (item['event_id'] ??
              'warn-$idx')
              .toString(),

          condition: cond,

          title:
          'Status ${cond.chipLabel.toUpperCase()}',

          summary: desc,

          when:
          _formatShortTime(timeRaw),

          longDate:
          _formatLongDate(timeRaw),

          message:
          '$desc pada node '
              '${item['node_id'] ?? 'NODE-01'}.',
        );
      },
    ).toList();
  }

  /// Histori sensor untuk Laboran dan Administrator.
  static Future<HistoryResponse>
  fetchHistory(
      HistoryPeriod period,
      SensorKind kind,
      int offset,
      ) async {
    final apiBaseUrl =
    await ensureBaseUrl();

    final uri = Uri.parse(
      '$apiBaseUrl/api/sensor/history'
          '?period=${period.name}'
          '&offset=$offset',
    );

    final res = await http
        .get(
      uri,
      headers: _headers(
        authenticated: true,
      ),
    )
        .timeout(
      const Duration(seconds: 5),
    );

    if (res.statusCode == 401 ||
        res.statusCode == 403) {
      throw Exception(
        'Sesi login tidak valid atau akses ditolak.',
      );
    }

    if (res.statusCode != 200) {
      throw Exception(
        'Gagal memuat data histori '
            '(${res.statusCode})',
      );
    }

    final json =
    jsonDecode(res.body)
    as Map<String, dynamic>;

    final labels =
    (json['labels'] as List<dynamic>)
        .map(
          (e) => e.toString(),
    )
        .toList();

    final key = switch (kind) {
      SensorKind.temperature =>
      'temperature',
      SensorKind.smoke => 'smoke',
      SensorKind.flame => 'flame',
    };

    final unit = switch (kind) {
      SensorKind.temperature => '°C',
      SensorKind.smoke => 'ppm',
      SensorKind.flame => 'status',
    };

    final rawValues =
    (json[key] as List<dynamic>)
        .map(
          (e) =>
          (e as num).toDouble(),
    )
        .toList();

    return HistoryResponse(
      dateLabel:
      (json['dateLabel'] ?? '-')
          .toString(),

      totalRecords:
      (json['totalRecords'] as num?)
          ?.toInt() ??
          0,

      data: HistoryData(
        labels: labels,
        values: rawValues,
        unit: unit,
      ),
    );
  }
}

class HistoryResponse {
  const HistoryResponse({
    required this.dateLabel,
    required this.totalRecords,
    required this.data,
  });

  final String dateLabel;
  final int totalRecords;
  final HistoryData data;
}