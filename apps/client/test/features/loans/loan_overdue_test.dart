import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/loans/domain/entities/organization.dart';

void main() {
  DateTime dayOffset(int offset) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + offset, 12);
  }

  Loan loan({required String state, DateTime? dueAt}) => Loan(
    id: 'loan-1',
    title: 'Livro',
    edition: 'Edição 1',
    state: state,
    isLender: true,
    dueAt: dueAt,
  );

  test('empréstimo vencido informa dias completos de atraso', () {
    final value = loan(state: 'borrowed', dueAt: dayOffset(-3));

    expect(value.isOverdue, isTrue);
    expect(value.daysOverdue, 3);
  });

  test('vencimento hoje ainda não é atraso', () {
    final value = loan(state: 'borrowed', dueAt: dayOffset(0));

    expect(value.isOverdue, isFalse);
    expect(value.daysOverdue, 0);
  });

  test('vencimento futuro não é atraso', () {
    final value = loan(state: 'borrowed', dueAt: dayOffset(2));

    expect(value.isOverdue, isFalse);
    expect(value.daysOverdue, 0);
  });

  test('estado pendente ou encerrado não é contado como atraso', () {
    expect(
      loan(state: 'pending_receipt', dueAt: dayOffset(-4)).isOverdue,
      isFalse,
    );
    expect(loan(state: 'returned', dueAt: dayOffset(-4)).isOverdue, isFalse);
    expect(loan(state: 'cancelled', dueAt: dayOffset(-4)).isOverdue, isFalse);
  });

  test('sem vencimento não gera atraso', () {
    final value = loan(state: 'borrowed');

    expect(value.isOverdue, isFalse);
    expect(value.daysOverdue, 0);
  });
}
