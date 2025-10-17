import 'package:flutter/widgets.dart';
import 'currency_notifier.dart';

class CurrencyScope extends InheritedNotifier<CurrencyNotifier> {
  const CurrencyScope({
    super.key,
    required CurrencyNotifier super.notifier,
    required super.child,
  });

  static CurrencyNotifier of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CurrencyScope>();
    assert(scope != null, 'CurrencyScope not found in context');
    return scope!.notifier!;
  }
}
