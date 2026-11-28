import 'dart:async';
import 'dart:convert';
import 'dart:io';

const int _discoveryPort = 4210;
const String _requestMessage = 'DISCOVER_PROTEKSI_BACKEND';
const String _responsePrefix = 'PROTEKSI_BACKEND';

const int _maxAttempts = 5;
const Duration _retryInterval = Duration(milliseconds: 700);
const Duration _discoveryTimeout = Duration(seconds: 5);

Future<List<InternetAddress>> _getBroadcastTargets() async {
  final targets = <String>{
    '255.255.255.255',
  };

  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );

    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        final parts = address.address.split('.');

        if (parts.length != 4) continue;

        // Directed broadcast jaringan lokal.
        // Contoh:
        // 192.168.1.15 -> 192.168.1.255
        targets.add(
          '${parts[0]}.${parts[1]}.${parts[2]}.255',
        );
      }
    }
  } catch (_) {
    // Broadcast global tetap digunakan jika pembacaan interface gagal.
  }

  return targets
      .map(InternetAddress.new)
      .toList();
}

Future<String?> discoverBackend() async {
  RawDatagramSocket? socket;
  StreamSubscription<RawSocketEvent>? subscription;
  Timer? retryTimer;
  Timer? timeoutTimer;

  try {
    socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      0,
    );

    socket.broadcastEnabled = true;

    final completer = Completer<String?>();

    subscription = socket.listen((event) {
      if (event != RawSocketEvent.read) return;

      final datagram = socket?.receive();
      if (datagram == null) return;

      final response = utf8.decode(
        datagram.data,
        allowMalformed: true,
      ).trim();

      final parts = response.split('|');

      if (parts.length != 3) return;
      if (parts[0] != _responsePrefix) return;

      final protocol = parts[1].trim().toLowerCase();

      if (protocol != 'http' && protocol != 'https') {
        return;
      }

      final port = int.tryParse(parts[2]);

      if (port == null || port < 1 || port > 65535) {
        return;
      }

      if (completer.isCompleted) return;

      final discoveredUrl =
          '$protocol://${datagram.address.address}:$port';

      completer.complete(discoveredUrl);
    });

    final targets = await _getBroadcastTargets();
    final requestData = utf8.encode(_requestMessage);

    int attempt = 0;

    void sendDiscovery() {
      if (completer.isCompleted) return;
      if (attempt >= _maxAttempts) return;

      attempt++;

      for (final target in targets) {
        try {
          socket?.send(
            requestData,
            target,
            _discoveryPort,
          );
        } catch (_) {
          // Coba target broadcast lainnya.
        }
      }
    }

    // Percobaan pertama langsung.
    sendDiscovery();

    // Kemudian ulang beberapa kali agar lebih stabil di HP fisik.
    retryTimer = Timer.periodic(
      _retryInterval,
          (_) {
        if (completer.isCompleted) {
          retryTimer?.cancel();
          return;
        }

        sendDiscovery();

        if (attempt >= _maxAttempts) {
          retryTimer?.cancel();
        }
      },
    );

    timeoutTimer = Timer(
      _discoveryTimeout,
          () {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      },
    );

    return await completer.future;
  } catch (_) {
    return null;
  } finally {
    retryTimer?.cancel();
    timeoutTimer?.cancel();

    await subscription?.cancel();

    socket?.close();
  }
}