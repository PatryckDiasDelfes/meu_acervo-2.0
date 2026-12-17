import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

abstract final class EditionMapper {
  static Edition decode(Map<String, dynamic> data) => Edition(
    id: data['id'] as String,
    title: data['title'] as String,
    workId: data['workId'] as String,
    category: Category.values.byName(data['category'] as String),
    label: data['label'] as String,
    author: data['author'] as String?,
    externalCover: data['externalCover'] == true,
    publisher: data['publisher'] as String?,
    isbn: data['isbn'] as String?,
    isPrivate: data['isPrivate'] == true,
  );
}
