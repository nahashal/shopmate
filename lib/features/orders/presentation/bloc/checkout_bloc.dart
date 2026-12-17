import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/crash/crash_reporter.dart';
import '../../../../core/utils/currency.dart';
import '../../../payments/domain/entities/payment_method.dart';
import '../../../payments/domain/entities/payment_request.dart';
import '../../../payments/domain/entities/payment_result.dart';
import '../../../payments/domain/repositories/payment_gateway.dart';
import '../../domain/repositories/order_repository.dart';
import 'checkout_event.dart';
import 'checkout_state.dart';

class CheckoutBloc extends Bloc<CheckoutEvent, CheckoutState> {
  final OrderRepository _repository;
  final PaymentGateway _paymentGateway;

  CheckoutBloc(this._repository, this._paymentGateway)
    : super(const CheckoutState()) {
    on<CheckoutSubmitted>(_onSubmitted);
  }

  /// Lets the screen hide "Pay online" on web/desktop or without a key.
  bool get onlinePaymentAvailable => _paymentGateway.isAvailable;

  Future<void> _onSubmitted(
    CheckoutSubmitted event,
    Emitter<CheckoutState> emit,
  ) async {
    if (state.isBusy) return;

    if (event.items.isEmpty) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          errorMessage: 'Your cart is empty.',
        ),
      );
      return;
    }

    CrashReporter.log(
      'Checkout submitted: ${event.items.length} items, '
      '${event.paymentMethod.name}',
    );
    CrashReporter.setKey('payment_method', event.paymentMethod.name);

    // Already paid on an earlier attempt? Don't charge again.
    String? paymentId = state.paidPaymentId;

    // ── 1. Take the payment (online only) ───────────────────────────
    if (event.paymentMethod == PaymentMethod.online && paymentId == null) {
      emit(state.copyWith(status: CheckoutStatus.awaitingPayment));

      final total = event.items.fold<double>(0, (acc, i) => acc + i.total);

      CrashReporter.log('Razorpay opened');
      final result = await _paymentGateway.pay(
        PaymentRequest(
          amountInPaise: Currency.usdToPaise(total),
          description: 'ShopMate order (${event.items.length} items)',
          customerName: event.address.fullName,
          customerEmail: event.customerEmail,
          customerPhone: event.address.phone,
        ),
      );

      switch (result) {
        case PaymentSuccess(paymentId: final id):
          paymentId = id;
          CrashReporter.log('Payment success: $id');
          CrashReporter.setKey('payment_id', id);

        case PaymentCancelled():
          CrashReporter.log('Payment cancelled by user');
          emit(
            state.copyWith(
              status: CheckoutStatus.idle,
              infoMessage: 'Payment cancelled. You have not been charged.',
            ),
          );
          return;

        case PaymentFailed(:final message):
          CrashReporter.log('Payment failed: $message');
          CrashReporter.recordError(
            'Razorpay payment failed: $message',
            StackTrace.current,
            reason: 'checkout payment',
          );
          emit(
            state.copyWith(
              status: CheckoutStatus.failure,
              errorMessage: message,
            ),
          );
          return;
      }
    } else if (paymentId != null) {
      CrashReporter.log('Retrying save for already-paid order $paymentId');
    }

    // ── 2. Save the order ───────────────────────────────────────────
    emit(
      state.copyWith(
        status: CheckoutStatus.submitting,
        paidPaymentId: paymentId, // saved in case the save fails
      ),
    );

    try {
      final orderId = await _repository.placeOrder(
        userId: event.userId,
        items: event.items,
        address: event.address,
        paymentMethod: event.paymentMethod.orderLabel,
        paymentId: paymentId,
      );

      CrashReporter.log('Order saved: $orderId');
      emit(state.copyWith(status: CheckoutStatus.success, orderId: orderId));
    } catch (error, stackTrace) {
      // The worst case: money taken, order not saved. We must know about it.
      CrashReporter.recordError(
        error,
        stackTrace,
        reason: paymentId != null
            ? 'Order save failed AFTER payment $paymentId'
            : 'Order save failed',
      );
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          errorMessage: paymentId != null
              ? 'Payment received ($paymentId), but we couldn\'t save your order. '
                    'Tap the button again. You won\'t be charged twice.'
              : 'Could not place your order. Check your connection and try again.',
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _paymentGateway.dispose(); // Remove Razorpay's listeners
    return super.close();
  }
}
