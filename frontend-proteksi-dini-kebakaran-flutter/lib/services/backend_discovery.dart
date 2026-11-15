import 'backend_discovery_stub.dart'
    if (dart.library.io) 'backend_discovery_io.dart' as implementation;

class BackendDiscovery {
  static Future<String?> discover() => implementation.discoverBackend();
}
