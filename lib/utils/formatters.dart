import 'package:intl/intl.dart';

final NumberFormat _currencyFormat =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

final NumberFormat _currencyFormatNoDecimals =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String formatCurrency(double amount) => _currencyFormat.format(amount);

String formatCurrencyNoDecimals(double amount) =>
    _currencyFormatNoDecimals.format(amount);

String formatDate(DateTime date) => DateFormat('dd MMM yyyy').format(date);

String formatDateTime(DateTime date) =>
    DateFormat('dd MMM yyyy, h:mm a').format(date);
