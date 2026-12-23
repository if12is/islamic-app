import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/word_meaning.dart';

const String wordMeaningsAsset = 'assets/data/word_meanings.json';

WordMeanings _parse(String source) =>
    WordMeanings.fromJson(jsonDecode(source) as Map<String, dynamic>);

/// The bundled word meanings, read once and off the UI thread.
final wordMeaningsProvider = FutureProvider<WordMeanings>((ref) async {
  final source = await rootBundle.loadString(wordMeaningsAsset, cache: false);
  return compute(_parse, source);
});
