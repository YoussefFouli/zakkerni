import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'palette.dart';

/// Arabic and right to left, light or dark as the device is.
class ZikrayApp extends StatelessWidget {
  const ZikrayApp({super.key, required this.home});
  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Zakkerni',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: themeFor(Brightness.light),
    darkTheme: themeFor(Brightness.dark),
    color: deepGreen,
    home: home,
  );
}
