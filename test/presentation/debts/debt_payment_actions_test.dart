import 'package:flutter_test/flutter_test.dart';

import 'package:stellar_pos/core/models/debt.dart';
import 'package:stellar_pos/presentation/debts/debt_payment_actions.dart';

void main() {
  test('formats the amount and client in the delete confirmation', () {
    final movement = DebtMovement(
      id: 'payment-1',
      clientId: 'client-1',
      clientName: 'Alex',
      type: DebtMovementType.payment,
      amount: 42.45,
      createdAt: DateTime(2026, 12, 6),
    );

    expect(
      DebtPaymentActions.deleteConfirmationMessage(movement),
      r'¿Deseas eliminar el abono de $42.45 de Alex?',
    );
  });
}
