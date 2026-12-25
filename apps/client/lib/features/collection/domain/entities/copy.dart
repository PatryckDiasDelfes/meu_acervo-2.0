import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

class Copy {
  const Copy({
    required this.id,
    required this.ordinal,
    required this.quantity,
    required this.edition,
    this.shelf,
    this.series = '',
    this.volume = 0,
    this.total = 0,
  });

  final String id;
  final int ordinal;
  final int quantity;
  final Edition edition;
  final String? shelf;
  final String series;
  final int volume;
  final int total;
}
