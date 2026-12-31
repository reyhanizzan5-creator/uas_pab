// setup onesignal
import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../config/app_config.dart';
import '../models/app_user.dart';

class OneSignalService {
  OneSignalService._();
  static final OneSignalService instance = OneSignalService._();

  bool _initialized = false;
  bool _loggedIn = false;
  final Set<String> _syncedFollowTags = {};
  Map<String, bool>? _pendingFollows;

  bool get isReady => _initialized && AppConfig.oneSignalConfigured;

  Future<void> init() async {
    if (!AppConfig.oneSignalConfigured) {
      debugPrint(
          'OneSignal belum dikonfigurasi. Isi ONESIGNAL_APP_ID di app_config.dart atau --dart-define.');
      return;
    }
    try {
      OneSignal.Debug.setLogLevel(
        kDebugMode ? OSLogLevel.verbose : OSLogLevel.none,
      );
      OneSignal.initialize(AppConfig.oneSignalAppId);

      OneSignal.Notifications.addForegroundWillDisplayListener((event) {
        event.preventDefault();
        event.notification.display();
      });

      _initialized = true;

      await ensurePermission();
    } catch (e) {
      debugPrint('OneSignalService.init gagal: $e');
    }
  }

  Future<void> ensurePermission() async {
    if (!isReady) return;
    try {
      final hasPerm = OneSignal.Notifications.permission;
      if (!hasPerm) {
        await OneSignal.Notifications.requestPermission(true);
      }
      final sub = OneSignal.User.pushSubscription;
      if (sub.optedIn != true) {
        await sub.optIn();
      }
      debugPrint(
        'OneSignal status: perm=${OneSignal.Notifications.permission}, '
        'optedIn=${sub.optedIn}, id=${sub.id}',
      );
    } catch (e) {
      debugPrint('OneSignalService.ensurePermission gagal: $e');
    }
  }

  Future<void> login(AppUser user, {String? pangkalanId}) async {
    if (!isReady) return;
    try {
      await ensurePermission();
      await OneSignal.login(user.id);
      _loggedIn = true;

      final tags = <String, String>{
        'role': user.role,
        'wilayah': 'sungailiat',
      };
      if (pangkalanId != null && pangkalanId.isNotEmpty) {
        tags['pangkalan_id'] = pangkalanId;
      }
      await OneSignal.User.addTags(tags);

      final pending = _pendingFollows;
      if (pending != null) {
        _pendingFollows = null;
        await syncFollowedTags(pending);
      }
    } catch (e) {
      debugPrint('OneSignalService.login gagal: $e');
    }
  }

  Future<void> syncFollowedTags(Map<String, bool> follows) async {
    if (!isReady) return;
    if (!_loggedIn) {
      _pendingFollows = Map<String, bool>.from(follows);
      return;
    }
    try {
      final toAdd = <String, String>{};
      final toRemove = <String>{};

      follows.forEach((id, notifAktif) {
        if (notifAktif) {
          toAdd['follow_$id'] = '1';
        } else {
          toRemove.add('follow_$id');
        }
      });
      for (final id in _syncedFollowTags) {
        if (!follows.containsKey(id)) {
          toRemove.add('follow_$id');
        }
      }

      if (toAdd.isNotEmpty) await OneSignal.User.addTags(toAdd);
      if (toRemove.isNotEmpty) {
        await OneSignal.User.removeTags(toRemove.toList());
      }

      _syncedFollowTags
        ..clear()
        ..addAll(follows.keys.where((id) => follows[id] == true));
      debugPrint('OneSignal follow tags tersinkron: ${toAdd.keys.toList()}');
    } catch (e) {
      debugPrint('OneSignalService.syncFollowedTags gagal: $e');
    }
  }

  Future<void> setFollowTag(String pangkalanId, bool aktif) async {
    if (!isReady) return;
    try {
      if (aktif) {
        await ensurePermission();
        await OneSignal.User.addTagWithKey('follow_$pangkalanId', '1');
        _syncedFollowTags.add(pangkalanId);
      } else {
        await OneSignal.User.removeTag('follow_$pangkalanId');
        _syncedFollowTags.remove(pangkalanId);
      }
      debugPrint('OneSignal tag follow_$pangkalanId = $aktif');
    } catch (e) {
      debugPrint('OneSignalService.setFollowTag gagal: $e');
    }
  }

  Future<void> logout() async {
    if (!isReady) return;
    try {
      if (_syncedFollowTags.isNotEmpty) {
        await OneSignal.User.removeTags(
          _syncedFollowTags.map((id) => 'follow_$id').toList(),
        );
        _syncedFollowTags.clear();
      }
      _pendingFollows = null;
      _loggedIn = false;
      await OneSignal.logout();
    } catch (e) {
      debugPrint('OneSignalService.logout gagal: $e');
    }
  }
}
