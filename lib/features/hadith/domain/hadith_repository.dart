import 'package:dartz/dartz.dart';

import '../../../core/utils/failure.dart';
import 'hadith.dart';

abstract class HadithRepository {
  Future<Either<Failure, HadithIndex>> index();

  Future<Either<Failure, Hadith>> hadith(int id);

  /// The ids matching [query] in titles and texts, Arabic without tashkeel or
  /// English without case, in the library's order.
  Future<Either<Failure, List<int>>> search(String query);
}
