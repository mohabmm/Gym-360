import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_base_url.dart';
import 'net_monitor.dart';
import 'net_status.dart';
import 'net_world.dart';

/// The phone, the server and the internet; a test puts its own in place.
final netWorldProvider = Provider<NetWorld>((ref) => PhoneNetWorld(apiBaseUrl: ApiBaseUrl.resolve()));

/// Whether Gym 360 can be reached now, and if not, why. One for the whole run of the app.
final netMonitorProvider =
    StateNotifierProvider<NetMonitor, NetStatus>((ref) => NetMonitor(ref.watch(netWorldProvider)));
