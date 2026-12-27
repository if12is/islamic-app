/// Removes from a crash report anything that could say something about the
/// person holding the phone.
///
/// Error messages are written by libraries, and libraries quote what they were
/// working on: a request URL with the coordinates in it, a file under the
/// user's name, the text that failed to parse. Everything that leaves the app
/// goes through here first.
library;

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

class CrashScrubber {
  CrashScrubber._();

  static const int _maxLength = 300;

  static final RegExp _urlQuery = RegExp(
    r'''([a-z][a-z0-9+.\-]*://[^\s?#'"<>]*)[?#][^\s'"<>]*''',
    caseSensitive: false,
  );

  static final RegExp _namedValue = RegExp(
    r'\b(latitude|longitude|lat|lng|lon|city|address|query|search|note|name|q)'
    r'''(["']?\s*[:=]\s*)("[^"]*"|'[^']*'|[^,;&)\]}\n]+)''',
    caseSensitive: false,
  );

  static final RegExp _decimal = RegExp(r'-?\d{1,3}\.\d{3,}');

  static final RegExp _email = RegExp(r'[\w.+\-]+@[\w\-]+\.[\w.\-]+');

  static final RegExp _path = RegExp(
    r'''(file://)?(([A-Za-z]:\\)|/(data|storage|sdcard|home|Users|var|private|mnt)/)[^'",\n)\]}]*''',
  );

  /// Any run of letters outside Latin script: in this app that is Arabic, and
  /// Arabic in an error message is content (a city, a note, a search).
  static final RegExp _nonLatin = RegExp(
    r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]+'
    r'([\s\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]*'
    r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]+)?',
  );

  static String scrub(String text) {
    var out = text
        .replaceAllMapped(_urlQuery, (m) => m[1]!)
        .replaceAll(_email, '<email>')
        .replaceAll(_path, '<path>')
        .replaceAllMapped(_namedValue, (m) => '${m[1]}${m[2]}<redacted>')
        .replaceAll(_decimal, '<number>')
        .replaceAll(_nonLatin, '<text>');
    if (out.length > _maxLength) {
      out = out.substring(0, _maxLength);
    }
    return out;
  }

  /// The error as it may be sent: its type and a scrubbed message.
  static String describe(Object error) {
    if (error is DioException) {
      // Only the host: paths and queries of these services carry the place.
      return 'DioException ${error.type.name} '
          '${error.response?.statusCode ?? '-'} '
          '${error.requestOptions.uri.host}';
    }
    // The source a FormatException quotes is whatever was being read.
    if (error is FormatException) {
      return 'FormatException: ${scrub(error.message)}';
    }
    final text = error.toString();
    final type = '${error.runtimeType}';
    return scrub(text.startsWith(type) ? text : '$type: $text');
  }

  /// A log line's own words. What follows a colon, and any number, is a value
  /// filled in at run time (a page read, an expression), so neither is sent.
  static String describeLog(String message) {
    final head = message.split(':').first;
    return scrub(head.replaceAll(RegExp(r'\d+'), '#'));
  }

  /// Being offline, or a slow server, is not a fault in the app. Reporting it
  /// would bury the real ones.
  static bool isExpected(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        error is HttpException) {
      return true;
    }
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.connectionError:
        case DioExceptionType.cancel:
          return true;
        default:
          final cause = error.error;
          return cause != null && isExpected(cause);
      }
    }
    final text = error.toString();
    return const [
      'SocketException',
      'Failed host lookup',
      'Network is unreachable',
      'Connection closed',
      'Connection reset',
      'Connection refused',
    ].any(text.contains);
  }
}
