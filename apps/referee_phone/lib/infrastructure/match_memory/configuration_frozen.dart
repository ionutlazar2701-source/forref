/// A configuration write was refused or had no authorization boundary.
final class ConfigurationFrozen implements Exception {
  ConfigurationFrozen(this.reason);

  final String reason;

  @override
  String toString() => 'ConfigurationFrozen($reason)';
}
