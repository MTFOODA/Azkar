/// Device-only identity for local worship data before account sign-in.
///
/// This namespace is never used for remote account synchronization. A signed-in
/// account always switches to its server-issued user ID.
abstract final class LocalGuestIdentity {
  static const id = 'device-local-guest';
}
