import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme.dart';
import 'visits/today_screen.dart';

void main() => runApp(const ProviderScope(child: Fieldlog()));

class Fieldlog extends StatelessWidget {
  const Fieldlog({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fieldlog',
    debugShowCheckedModeBanner: false,
    theme: fieldTheme,
    home: const TodayScreen(),
  );
}
