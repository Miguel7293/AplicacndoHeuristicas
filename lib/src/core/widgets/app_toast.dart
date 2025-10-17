import 'package:flutter/material.dart';

void showToast(BuildContext context, String msg, {Color? bg}) {
  final theme = Theme.of(context);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: bg ?? theme.colorScheme.primary,
      duration: const Duration(milliseconds: 1400),
    ),
  );
}
