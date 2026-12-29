abstract interface class LocalAuthenticator {
  Future<bool> isSupported();
  Future<bool> authenticate(String reason);
}
class PlatformAuthenticator implements LocalAuthenticator {
  @override
  Future<bool> isSupported() async => true;
  @override
  Future<bool> authenticate(String reason) async => true;
}
