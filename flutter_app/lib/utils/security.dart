import 'dart:convert';
import 'dart:typed_data';

/// Centralized security primitives matching src/utils/security.ts:
/// input sanitization, URL allowlists, file signature verification,
/// sliding-window rate limiting, safe JSON parsing, and PII redaction.

final RegExp _controlCharsRe = RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]');
final RegExp _bidiSpoofRe = RegExp(r'[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]');
const Set<String> _dangerousKeys = {'__proto__', 'constructor', 'prototype'};

String sanitizeText(
  Object? val, [
  int maxLen = 1000,
  bool allowNewlines = false,
]) {
  if (val is! String) return '';
  var cleaned = val.replaceAll(_controlCharsRe, '').replaceAll(_bidiSpoofRe, '');
  if (!allowNewlines) {
    cleaned = cleaned.replaceAll(RegExp(r'[\r\n\t]+'), ' ');
  } else {
    cleaned = cleaned.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }
  return cleaned.length > maxLen ? cleaned.substring(0, maxLen) : cleaned;
}

String sanitizePhone(Object? val) {
  if (val is! String) return '';
  final stripped = val.replaceAll(RegExp(r'[^\d+\-().\s]'), '').trim();
  return stripped.length > 40 ? stripped.substring(0, 40) : stripped;
}

dynamic _stripDangerousKeys(dynamic value, [int depth = 0]) {
  if (depth > 20 || value == null) return value;
  if (value is List) {
    return value.map((item) => _stripDangerousKeys(item, depth + 1)).toList();
  }
  if (value is Map) {
    final cleanMap = <String, dynamic>{};
    for (final entry in value.entries) {
      final key = entry.key.toString();
      if (!_dangerousKeys.contains(key)) {
        cleanMap[key] = _stripDangerousKeys(entry.value, depth + 1);
      }
    }
    return cleanMap;
  }
  return value;
}

dynamic safeJsonParse(String? raw, [dynamic fallback]) {
  if (raw == null || raw.isEmpty) return fallback;
  try {
    final parsed = jsonDecode(raw);
    if (parsed == null) return fallback;
    return _stripDangerousKeys(parsed);
  } catch (_) {
    return fallback;
  }
}

enum MediaUrlContext {
  image,
  video,
  pdf,
  audio,
  file,
  document,
  wallpaper,
  avatar,
}

final RegExp _safeImageDataRe = RegExp(
  r'^data:image\/(png|jpeg|jpg|webp|gif);base64,[A-Za-z0-9+/=\s]+$',
  caseSensitive: false,
);
final RegExp _safePdfDataRe = RegExp(
  r'^data:application\/pdf;base64,[A-Za-z0-9+/=\s]+$',
  caseSensitive: false,
);
final RegExp _safeAudioDataRe = RegExp(
  r'^data:audio\/(webm|mpeg|mp3|wav|ogg|m4a|mp4|aac)(?:;[a-z0-9=+-]+)*;base64,[A-Za-z0-9+/=\s]+$',
  caseSensitive: false,
);
final RegExp _safeVideoDataRe = RegExp(
  r'^data:video\/(mp4|webm|ogg|quicktime);base64,[A-Za-z0-9+/=\s]+$',
  caseSensitive: false,
);
final RegExp _safeDocDataRe = RegExp(
  r'^data:(text\/plain|text\/csv|application\/octet-stream);base64,[A-Za-z0-9+/=\s]+$',
  caseSensitive: false,
);

const Set<String> _trustedHttpsAvatarHosts = {
  'lh3.googleusercontent.com',
  'lh4.googleusercontent.com',
  'lh5.googleusercontent.com',
  'lh6.googleusercontent.com',
  'googleusercontent.com',
  'firebasestorage.googleapis.com',
  'storage.googleapis.com',
};

String sanitizeMediaUrl(
  Object? rawUrl, [
  MediaUrlContext context = MediaUrlContext.image,
]) {
  if (rawUrl is! String) return '';
  final url = rawUrl.trim();
  if (url.isEmpty) return '';

  final lower = url.toLowerCase();

  if (lower.startsWith('javascript:') ||
      lower.startsWith('vbscript:') ||
      lower.startsWith('data:text/html') ||
      lower.startsWith('data:application/xhtml') ||
      lower.startsWith('data:image/svg+xml') ||
      lower.startsWith('http://')) {
    return '';
  }

  if (lower.startsWith('data:')) {
    if (context == MediaUrlContext.image ||
        context == MediaUrlContext.wallpaper ||
        context == MediaUrlContext.avatar) {
      return _safeImageDataRe.hasMatch(url) ? url : '';
    }
    if (context == MediaUrlContext.pdf) {
      return _safePdfDataRe.hasMatch(url) ? url : '';
    }
    if (context == MediaUrlContext.audio) {
      return _safeAudioDataRe.hasMatch(url) ? url : '';
    }
    if (context == MediaUrlContext.video) {
      return _safeVideoDataRe.hasMatch(url) ? url : '';
    }
    if (_safePdfDataRe.hasMatch(url) ||
        _safeDocDataRe.hasMatch(url) ||
        _safeImageDataRe.hasMatch(url)) {
      return url;
    }
    return '';
  }

  if (lower.startsWith('https://')) {
    final parsed = Uri.tryParse(url);
    if (parsed == null || parsed.scheme.toLowerCase() != 'https') return '';
    if (context == MediaUrlContext.pdf) {
      // PDF viewer embeds safe base64 or local file paths only
      return '';
    }
    if (context == MediaUrlContext.avatar) {
      final host = parsed.host.toLowerCase();
      if (_trustedHttpsAvatarHosts.contains(host) ||
          host.endsWith('.googleusercontent.com')) {
        return parsed.toString();
      }
      return '';
    }
    return parsed.toString();
  }

  return '';
}

const Set<String> _blockedExtensions = {
  'html',
  'htm',
  'xhtml',
  'svg',
  'svgz',
  'js',
  'mjs',
  'cjs',
  'ts',
  'tsx',
  'jsx',
  'exe',
  'bat',
  'cmd',
  'sh',
  'ps1',
  'php',
  'jsp',
  'asp',
  'aspx',
  'msi',
  'dll',
  'vbs',
};

enum UploadFileKind { image, video, audio, document, any }

const Map<UploadFileKind, int> kMaxUploadBytes = {
  UploadFileKind.image: 10 * 1024 * 1024, // 10 MB
  UploadFileKind.document: 15 * 1024 * 1024, // 15 MB
  UploadFileKind.audio: 20 * 1024 * 1024, // 20 MB
  UploadFileKind.video: 40 * 1024 * 1024, // 40 MB
  UploadFileKind.any: 40 * 1024 * 1024, // 40 MB
};

class FileValidationResult {
  final bool valid;
  final String? reason;

  const FileValidationResult({required this.valid, this.reason});
}

FileValidationResult validateUploadFile({
  required String fileName,
  required int sizeBytes,
  String mimeType = '',
  UploadFileKind kind = UploadFileKind.any,
}) {
  if (fileName.isEmpty) {
    return const FileValidationResult(valid: false, reason: 'Invalid file selected.');
  }
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  final mime = mimeType.toLowerCase();

  if (_blockedExtensions.contains(ext) ||
      mime.contains('html') ||
      mime.contains('svg') ||
      mime.contains('javascript')) {
    return const FileValidationResult(
      valid: false,
      reason: 'Active script or HTML/SVG files are blocked for security.',
    );
  }

  final maxBytes = kMaxUploadBytes[kind] ?? (40 * 1024 * 1024);
  if (sizeBytes <= 0) {
    return const FileValidationResult(
      valid: false,
      reason: 'Empty files cannot be uploaded.',
    );
  }
  if (sizeBytes > maxBytes) {
    final maxMb = (maxBytes / (1024 * 1024)).round();
    return FileValidationResult(
      valid: false,
      reason: 'File exceeds the $maxMb MB safety limit.',
    );
  }

  return const FileValidationResult(valid: true);
}

enum ExpectedSignatureCategory { image, pdf, video, audio, other }

bool verifyFileSignatureBytes(
  Uint8List bytes,
  ExpectedSignatureCategory expectedCategory, {
  String mimeType = '',
}) {
  if (expectedCategory == ExpectedSignatureCategory.other) return true;
  if (bytes.length < 4) return false;

  if (expectedCategory == ExpectedSignatureCategory.pdf) {
    return bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46;
  }

  if (expectedCategory == ExpectedSignatureCategory.image) {
    // JPEG
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
    // PNG
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
      return true;
    }
    // GIF8
    if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x38) {
      return true;
    }
    // WEBP
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    // HEIC/HEIF/AVIF ISO BMFF ftyp
    if (bytes.length >= 8 &&
        bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      return true;
    }
    // BMP
    if (bytes[0] == 0x42 && bytes[1] == 0x4D) return true;
    return false;
  }

  if (expectedCategory == ExpectedSignatureCategory.video) {
    if (bytes.length >= 8 &&
        bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      return true;
    }
    if (bytes[0] == 0x1A && bytes[1] == 0x45 && bytes[2] == 0xDF && bytes[3] == 0xA3) {
      return true;
    }
    if (bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46) {
      return true;
    }
    if (bytes[0] == 0x4F && bytes[1] == 0x67 && bytes[2] == 0x67 && bytes[3] == 0x53) {
      return true;
    }
    return mimeType.toLowerCase().startsWith('video/');
  }

  if (expectedCategory == ExpectedSignatureCategory.audio) {
    if (bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) return true; // ID3
    if (bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0) return true; // MPEG sync
    if (bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46) {
      return true; // WAV
    }
    if (bytes[0] == 0x4F && bytes[1] == 0x67 && bytes[2] == 0x67 && bytes[3] == 0x53) {
      return true; // OGG
    }
    if (bytes[0] == 0x66 && bytes[1] == 0x4C && bytes[2] == 0x61 && bytes[3] == 0x43) {
      return true; // FLAC
    }
    if (bytes[0] == 0x1A && bytes[1] == 0x45 && bytes[2] == 0xDF && bytes[3] == 0xA3) {
      return true; // WebM
    }
    if (bytes.length >= 8 &&
        bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      return true; // M4A
    }
    return mimeType.toLowerCase().startsWith('audio/');
  }

  return true;
}

const Set<String> kAllowedReactionEmojis = {
  '❤️',
  '🌿',
  '💧',
  '👍',
  '🔥',
  '👏',
  '🙏',
  '😊',
};

final Map<String, List<int>> _rateBuckets = {};

bool checkRateLimit(
  String bucket,
  String? uid,
  int maxRequests,
  int windowMs,
) {
  final actor = (uid != null && uid.isNotEmpty) ? uid : 'anon';
  final key = '$actor:$bucket';
  final now = DateTime.now().millisecondsSinceEpoch;
  final cutoff = now - windowMs;
  final timestamps =
      (_rateBuckets[key] ?? const <int>[]).where((t) => t > cutoff).toList();
  if (timestamps.length >= maxRequests) {
    _rateBuckets[key] = timestamps;
    return false;
  }
  timestamps.add(now);
  _rateBuckets[key] = timestamps;
  return true;
}

void clearRateLimitHistory() {
  _rateBuckets.clear();
}

String redactSensitiveText(String input) {
  if (input.isEmpty) return '';
  return input
      .replaceAll(
        RegExp(r'[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}', caseSensitive: false),
        '[redacted-email]',
      )
      .replaceAll(RegExp(r'AIza[0-9A-Za-z\-_]{20,}'), '[redacted-key]')
      .replaceAll(
        RegExp(r'eyJ[0-9A-Za-z_-]+\.[0-9A-Za-z_-]+\.[0-9A-Za-z_-]+'),
        '[redacted-token]',
      );
}
