import 'package:url_launcher/url_launcher.dart';

import '../models/dossier_item.dart';

typedef UriLaunchDelegate =
    Future<bool> Function(Uri uri, {LaunchMode mode});

/// Injectable wrapper around `url_launcher` that enforces safe URI schemes
/// (`tel`, `mailto`, `https`, `http`) before delegating to the OS.
class ExternalActionLauncher {
  const ExternalActionLauncher({this.launchDelegate});

  final UriLaunchDelegate? launchDelegate;

  static Future<bool> _defaultLaunch(
    Uri uri, {
    LaunchMode mode = LaunchMode.externalApplication,
  }) {
    return launchUrl(uri, mode: mode);
  }

  bool isAllowedUri(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    switch (scheme) {
      case 'https':
      case 'http':
        return uri.hasAuthority && uri.host.trim().isNotEmpty;
      case 'tel':
        final path = uri.path.trim();
        return path.isNotEmpty &&
            RegExp(r'\d').hasMatch(path) &&
            RegExp(r'^[0-9+\-().]+$').hasMatch(path);
      case 'mailto':
        final path = uri.path.trim();
        return path.isNotEmpty &&
            path.contains('@') &&
            !path.contains(RegExp(r'\s'));
      default:
        return false;
    }
  }

  Future<bool> launchUri(
    Uri uri, {
    LaunchMode mode = LaunchMode.externalApplication,
  }) async {
    if (!isAllowedUri(uri)) return false;
    try {
      final delegate = launchDelegate ?? _defaultLaunch;
      return await delegate(uri, mode: mode);
    } catch (_) {
      return false;
    }
  }

  Future<bool> callPhone(String phoneNumber) {
    final cleaned = phoneNumber.replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return Future.value(false);
    return launchUri(Uri(scheme: 'tel', path: cleaned));
  }

  Future<bool> sendEmail(String email, {String? subject}) {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return Future.value(false);
    final trimmedSubject = subject?.trim();
    final uri = Uri(
      scheme: 'mailto',
      path: trimmed,
      query: (trimmedSubject != null && trimmedSubject.isNotEmpty)
          ? 'subject=${Uri.encodeComponent(trimmedSubject)}'
          : null,
    );
    return launchUri(uri);
  }

  Future<bool> openUrl(String url) {
    final uri = parseValidHttpUrl(url);
    if (uri == null) return Future.value(false);
    return launchUri(uri, mode: LaunchMode.externalApplication);
  }
}
