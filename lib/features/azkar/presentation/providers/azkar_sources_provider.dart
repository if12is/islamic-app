import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/azkar_sources_loader.dart';
import '../../domain/azkar_source.dart';

/// Loaded the first time a dhikr page asks.
final azkarSourcesProvider = FutureProvider<AzkarSources>(
  (ref) => AzkarSourcesLoader.load(),
);
