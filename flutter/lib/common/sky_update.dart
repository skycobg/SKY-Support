import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

enum SkyUpdateState { idle, downloading, failed }

/// SKY: tells about a newer version on Android and macOS (on Windows the service installs it by itself, on
/// iPhone TestFlight does). Android downloads the apk and opens the system installer; macOS opens the dmg's link.
class SkyUpdate {
  /// The newer version on our server, empty when there is none.
  static final latest = ''.obs;
  static final state = SkyUpdateState.idle.obs;
  static String url = '';
  static String _apk = '';
  static DateTime? _lastCheck;
  static Timer? _timer;

  static const _interval = Duration(hours: 24);

  static String get message =>
      '${translate("new-version-of-{${bind.mainGetAppNameSync()}}-tip")} (${latest.value}).';

  /// At the start of the app, then once a day while it stays open; after a failure, again in an hour.
  static void start() {
    if (!isAndroid && !isMacOS) return;
    _checkIfDue();
    _timer ??= Timer.periodic(const Duration(hours: 1), (_) => _checkIfDue());
  }

  static void _checkIfDue() {
    final last = _lastCheck;
    if (last == null || DateTime.now().difference(last) >= _interval) check();
  }

  /// Asks our server; the answer of `main_sky_check_update`.
  static Future<Map<String, dynamic>> check() async {
    Map<String, dynamic> r;
    try {
      r = jsonDecode(await bind.mainSkyCheckUpdate());
    } catch (e) {
      r = {'error': '$e'};
    }
    apply(r);
    return r;
  }

  @visibleForTesting
  static void apply(Map<String, dynamic> r) {
    if (r['error'] != null) {
      debugPrint('sky update: ${r['error']}');
      return;
    }
    _lastCheck = DateTime.now();
    final version = r['newer'] == true ? '${r['latest']}' : '';
    if (version != latest.value) _apk = '';
    url = '${r['url'] ?? ''}';
    latest.value = version;
  }

  /// Android: downloads the apk (our Rust side checks its sha256) and opens the system installer.
  static Future<void> install() async {
    if (state.value == SkyUpdateState.downloading) return;
    state.value = SkyUpdateState.downloading;
    try {
      if (_apk.isEmpty || !File(_apk).existsSync()) {
        final dir = await getTemporaryDirectory();
        final r = jsonDecode(await bind.mainSkyDownloadUpdate(dir: dir.path));
        if (r['error'] != null) throw Exception(r['error']);
        _apk = r['path'];
      }
      final opened = await gFFI.invokeMethodWithResult<bool>(
          AndroidChannel.kSkyInstallApk, _apk);
      if (opened != true) throw Exception('the installer did not open');
      state.value = SkyUpdateState.idle;
    } catch (e) {
      debugPrint('sky update: $e');
      state.value = SkyUpdateState.failed;
    }
  }
}

/// The notice on the Android home page.
class SkyUpdateBanner extends StatelessWidget {
  const SkyUpdateBanner({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) => Obx(() => SkyUpdate.latest.isEmpty
      ? const SizedBox.shrink()
      : SkyUpdateCard(
          message: SkyUpdate.message,
          state: SkyUpdate.state.value,
          onUpdate: SkyUpdate.install,
        ));
}

class SkyUpdateCard extends StatelessWidget {
  final String message;
  final SkyUpdateState state;
  final VoidCallback onUpdate;

  const SkyUpdateCard(
      {Key? key,
      required this.message,
      required this.state,
      required this.onUpdate})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final downloading = state == SkyUpdateState.downloading;
    final failed = state == SkyUpdateState.failed;
    const text = TextStyle(color: Colors.white, fontSize: 15);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
          color: const Color(0xFF0B57D0),
          borderRadius: BorderRadius.circular(13)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
                failed ? '$message\n${translate('sky-update-failed')}' : message,
                style: text),
          ),
          const SizedBox(height: 8),
          if (downloading) ...[
            Semantics(
              liveRegion: true,
              child: Text(translate('sky-update-downloading'), style: text),
            ),
            const SizedBox(height: 8),
            const LinearProgressIndicator(
                color: Colors.white, backgroundColor: Colors.white24),
          ] else
            ElevatedButton(
              onPressed: onUpdate,
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF0B57D0),
                  minimumSize: const Size(120, 48)),
              child: Text(translate(failed ? 'Retry' : 'sky-update-now')),
            ),
        ],
      ),
    );
  }
}
