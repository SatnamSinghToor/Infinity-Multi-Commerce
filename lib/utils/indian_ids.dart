// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for indian ids.

import 'package:flutter/services.dart';

class IndianIds {
  const IndianIds._();

  static final pan = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');

  static final gst = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );

  static final ifsc = RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$');

  static final upi = RegExp(r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$');

  static final bankAccount = RegExp(r'^[0-9]{9,18}$');

  static final fssai = RegExp(r'^[0-9]{14}$');

  static final pincode = RegExp(r'^[1-9][0-9]{5}$');

  static bool isPan(String v) => pan.hasMatch(v.trim());
  static bool isGst(String v) => gst.hasMatch(v.trim());
  static bool isIfsc(String v) => ifsc.hasMatch(v.trim());
  static bool isUpi(String v) => upi.hasMatch(v.trim());
  static bool isBankAccount(String v) => bankAccount.hasMatch(v.trim());
  static bool isFssai(String v) => fssai.hasMatch(v.trim());
  static bool isPincode(String v) => pincode.hasMatch(v.trim());

  static List<TextInputFormatter> upperCode(int length) => [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
    _UpperCase(),
    LengthLimitingTextInputFormatter(length),
  ];

  static List<TextInputFormatter> digits(int length) => [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(length),
  ];

  static List<TextInputFormatter> get upiFormatters => [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(80),
  ];
}

class _UpperCase extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}
