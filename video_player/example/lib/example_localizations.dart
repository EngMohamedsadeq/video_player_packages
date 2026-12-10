// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: public_member_api_docs

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

typedef ExampleMessage = ({String en, String ar});

String tr(BuildContext context, String en, String ar) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

String translateMessage(BuildContext context, ExampleMessage message) =>
    tr(context, message.en, message.ar);

class ExampleLanguage extends InheritedWidget {
  const ExampleLanguage({
    super.key,
    required this.onToggle,
    required super.child,
  });

  final VoidCallback onToggle;

  static ExampleLanguage? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ExampleLanguage>();

  @override
  bool updateShouldNotify(ExampleLanguage oldWidget) =>
      onToggle != oldWidget.onToggle;
}

class ExampleLanguageButton extends StatelessWidget {
  const ExampleLanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final ExampleLanguage? language = ExampleLanguage.maybeOf(context);
    if (language == null) {
      return const SizedBox.shrink();
    }
    return TextButton(
      onPressed: language.onToggle,
      child: Text(tr(context, 'العربية', 'English')),
    );
  }
}
