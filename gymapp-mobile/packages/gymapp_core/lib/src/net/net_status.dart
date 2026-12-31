/// What stands between the app and the Gym 360 server, if anything. "No internet" and "our server is
/// down" are kept apart: telling somebody to check a net that works sends them looking for a fault
/// that is not theirs.
enum NetStatus {
  online,

  /// The phone is on no network at all (flight mode, a basement, Wi-Fi and data both off).
  noNetwork,

  /// The phone is on a network that leads nowhere: the gym's Wi-Fi has no internet, the data ran out.
  noInternet,

  /// The internet works and Gym 360 does not answer.
  serverDown;

  bool get isOnline => this == online;

  /// The person's own net is what is missing.
  bool get isNoInternet => this == noNetwork || this == noInternet;
}
