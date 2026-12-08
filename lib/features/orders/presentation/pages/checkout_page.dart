import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency.dart';
import '../../../../injection_container.dart';
import '../../../addresses/domain/entities/saved_address.dart';
import '../../../addresses/presentation/bloc/address_bloc.dart';
import '../../../authentication/presentation/bloc/auth_bloc.dart';
import '../../../authentication/presentation/widgets/auth_text_field.dart';
import '../../../cart/domain/entities/cart_item.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../payments/domain/entities/payment_method.dart';
import '../../domain/entities/shipping_address.dart';
import '../bloc/checkout_bloc.dart';
import '../bloc/checkout_event.dart';
import '../bloc/checkout_state.dart';
import 'order_success_page.dart';

class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    // A fresh CheckoutBloc (and payment gateway) for this screen only
    return BlocProvider(
      create: (_) => getIt<CheckoutBloc>(),
      child: const _CheckoutView(),
    );
  }
}

class _CheckoutView extends StatefulWidget {
  const _CheckoutView();

  @override
  State<_CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<_CheckoutView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _pinController = TextEditingController();

  late final List<CartItem> _items;
  late final bool _onlineAvailable;
  late PaymentMethod _paymentMethod;

  @override
  void initState() {
    super.initState();

    // Take a copy of the cart when checkout opens
    _items = List.of(context.read<CartBloc>().state.items);

    // Online payment only where Razorpay works (Android/iOS + key set)
    _onlineAvailable = context.read<CheckoutBloc>().onlinePaymentAvailable;
    _paymentMethod = _onlineAvailable
        ? PaymentMethod.online
        : PaymentMethod.cashOnDelivery;

    // Pre-fill from the default saved address, or just the name
    final defaultAddress = context.read<AddressBloc>().state.defaultAddress;
    if (defaultAddress != null) {
      _fillFrom(defaultAddress.address);
    } else {
      final user = context.read<AuthBloc>().state.user;
      _nameController.text = user?.displayName ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _fillFrom(ShippingAddress address) {
    _nameController.text = address.fullName;
    _phoneController.text = address.phone;
    _addressController.text = address.addressLine;
    _cityController.text = address.city;
    _pinController.text = address.pinCode;
  }

  Future<void> _pickSavedAddress(List<SavedAddress> addresses) async {
    final picked = await showModalBottomSheet<SavedAddress>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Choose an address',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            for (final saved in addresses)
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(
                  saved.isDefault ? '${saved.label} (default)' : saved.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${saved.address.fullName}\n${saved.address.formatted}',
                ),
                isThreeLine: true,
                onTap: () => Navigator.pop(sheetContext, saved),
              ),
          ],
        ),
      ),
    );

    if (picked != null) {
      setState(() => _fillFrom(picked.address));
    }
  }

  double get _subtotal =>
      _items.fold<double>(0, (sum, item) => sum + item.total);

  void _placeOrder() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final user = context.read<AuthBloc>().state.user;
    if (user == null) return;

    context.read<CheckoutBloc>().add(
      CheckoutSubmitted(
        userId: user.id,
        customerEmail: user.email,
        items: _items,
        address: ShippingAddress(
          fullName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          addressLine: _addressController.text.trim(),
          city: _cityController.text.trim(),
          pinCode: _pinController.text.trim(),
        ),
        paymentMethod: _paymentMethod,
      ),
    );
  }

  // Validators
  String? _required(String? value, String field) {
    if ((value ?? '').trim().isEmpty) return 'Enter your $field';
    return null;
  }

  String? _phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length != 10) return 'Enter a 10-digit phone number';
    return null;
  }

  String? _pin(String? value) {
    if (!RegExp(r'^\d{6}$').hasMatch((value ?? '').trim())) {
      return 'Enter a 6-digit PIN';
    }
    return null;
  }

  String _buttonLabel(CheckoutState state) {
    if (state.status == CheckoutStatus.awaitingPayment) {
      return 'Waiting for payment...';
    }
    if (state.paidPaymentId != null) return 'Retry saving order';

    return _paymentMethod == PaymentMethod.online
        ? 'Pay ${Currency.inr(_subtotal)}'
        : 'Place order · \$${_subtotal.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CheckoutBloc, CheckoutState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.infoMessage != current.infoMessage,
      listener: (context, state) {
        if (state.status == CheckoutStatus.success) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => OrderSuccessPage(
                orderId: state.orderId!,
                paidOnline: state.paidPaymentId != null,
              ),
            ),
          );
          return;
        }

        final message = state.errorMessage ?? state.infoMessage;
        if (message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        // Block the back button while paying or saving
        return PopScope(
          canPop: !state.isBusy,
          child: Scaffold(
            appBar: AppBar(
              title: const Text(
                'Checkout',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            body: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // ── Shipping address ────────────────────────────
                  Row(
                    children: [
                      const Expanded(child: _SectionTitle('Shipping address')),
                      if (context
                          .watch<AddressBloc>()
                          .state
                          .addresses
                          .isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TextButton.icon(
                            onPressed: () => _pickSavedAddress(
                              context.read<AddressBloc>().state.addresses,
                            ),
                            icon: const Icon(Icons.bookmark_outline, size: 18),
                            label: const Text('Saved'),
                          ),
                        ),
                    ],
                  ),
                  AuthTextField(
                    controller: _nameController,
                    label: 'Full name',
                    icon: Icons.person_outline,
                    keyboardType: TextInputType.name,
                    validator: (value) => _required(value, 'name'),
                  ),
                  const SizedBox(height: 12),
                  AuthTextField(
                    controller: _phoneController,
                    label: 'Phone number',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    validator: _phone,
                  ),
                  const SizedBox(height: 12),
                  AuthTextField(
                    controller: _addressController,
                    label: 'House, street, area',
                    icon: Icons.home_outlined,
                    keyboardType: TextInputType.streetAddress,
                    validator: (value) => _required(value, 'address'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: AuthTextField(
                          controller: _cityController,
                          label: 'City',
                          icon: Icons.location_city_outlined,
                          validator: (value) => _required(value, 'city'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: AuthTextField(
                          controller: _pinController,
                          label: 'PIN',
                          icon: Icons.pin_drop_outlined,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          validator: _pin,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // ── Payment ─────────────────────────────────────
                  const _SectionTitle('Payment'),
                  _PaymentOption(
                    method: PaymentMethod.online,
                    icon: Icons.account_balance_wallet_outlined,
                    selected: _paymentMethod == PaymentMethod.online,
                    enabled: _onlineAvailable && !state.isBusy,
                    disabledNote: _onlineAvailable
                        ? null
                        : 'Not available on this device',
                    onTap: () =>
                        setState(() => _paymentMethod = PaymentMethod.online),
                  ),
                  const SizedBox(height: 10),
                  _PaymentOption(
                    method: PaymentMethod.cashOnDelivery,
                    icon: Icons.payments_outlined,
                    selected: _paymentMethod == PaymentMethod.cashOnDelivery,
                    // Can't switch to COD after paying online
                    enabled: !state.isBusy && state.paidPaymentId == null,
                    onTap: () => setState(
                      () => _paymentMethod = PaymentMethod.cashOnDelivery,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // ── Order summary ───────────────────────────────
                  const _SectionTitle('Order summary'),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        for (final item in _items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${item.product.title} × ${item.quantity}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  '\$${item.total.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const Divider(height: 24),
                        _summaryRow(
                          'Subtotal',
                          '\$${_subtotal.toStringAsFixed(2)}',
                        ),
                        _summaryRow('Shipping', 'Free'),
                        const SizedBox(height: 4),
                        _summaryRow(
                          'Total',
                          '\$${_subtotal.toStringAsFixed(2)}',
                          isTotal: true,
                        ),
                        if (_paymentMethod == PaymentMethod.online)
                          _summaryRow('You pay (INR)', Currency.inr(_subtotal)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: state.isBusy ? null : _placeOrder,
                    child: state.status == CheckoutStatus.submitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(_buttonLabel(state)),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _summaryRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 17 : 14,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              color: isTotal ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentOption extends StatelessWidget {
  final PaymentMethod method;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final String? disabledNote;
  final VoidCallback onTap;

  const _PaymentOption({
    required this.method,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.disabledNote,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled || selected ? 1 : 0.5,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.divider,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: AppColors.primaryDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        method.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        disabledNote ?? method.subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected
                      ? AppColors.primaryDark
                      : AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
