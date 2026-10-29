import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: WordivateApp(),
    ),
  );
}

class WordivateApp extends ConsumerWidget {
  final ThemeData? theme;
  final ThemeData? darkTheme;

  const WordivateApp({
    super.key,
    this.theme,
    this.darkTheme,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Wordivate',
      debugShowCheckedModeBanner: false,
      theme: theme ?? AppTheme.lightTheme,
      darkTheme: darkTheme ?? AppTheme.darkTheme,
      themeMode: ThemeMode.dark, // AMOLED Dark by default
      routerConfig: router,
    );
  }
}
