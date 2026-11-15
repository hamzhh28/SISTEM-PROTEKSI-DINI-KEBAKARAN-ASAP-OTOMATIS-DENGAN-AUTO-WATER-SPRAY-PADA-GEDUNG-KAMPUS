import 'dart:async';
import 'dart:convert';
import 'dart:io';

const int _discoveryPort = 4210;
const String _requestMessage = 'DISCOVER_PROTEKSI_BACKEND';
const String _responsePrefix = 'PROTEKSI_BACKEND';

Future<String?> discoverBackend() async {
  RawDatagramSocket? socket;
  StreamSubscription<RawSocketEvent>? subscription;
  Timer? timer;

  try {
    socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;

    final completer = Completer<String?>();

    subscription = socket.listen((event) {
      if (event != RawSocketEvent.read) return;

      final datagram = socket?.receive();
      if (datagram == null) return;

      final response = utf8.decode(datagram.data).trim();
      final parts = response.split('|');

      if (parts.length != 3 || parts[0] != _responsePrefix) return;

      final protocol = parts[1] == 'https' ? 'https' : 'http';
      final port = int.tryParse(parts[2]);
      if (port == null || completer.isCompleted) return;

      completer.complete(
        '$protocol://${datagram.address.address}:$port',
      );
    });

    socket.send(
      utf8.encode(_requestMessage),
      InternetAddress('255.255.255.255'),
      _discoveryPort,
    );

    timer = Timer(const Duration(seconds: 2), () {
      if (!completer.isCompleted) completer.complete(null);
    });

    return await completer.future;
  } catch (_) {
    return null;
  } finally {
    timer?.cancel();
    await subscription?.cancel();
    socket?.close();
  }
}
