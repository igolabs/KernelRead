import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/library_screen.dart';
import 'services/library.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    const fonts = ['Literata', 'Merriweather', 'Lora', 'EBGaramond', 'Inter', 'AtkinsonHyperlegible', 'Lexend', 'OpenDyslexic'];
    for (final font in fonts) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('assets/fonts/licences/$font.txt'));
    }
  });
  runApp(KernleafApp(library: await Library.open()));
}

class KernleafApp extends StatelessWidget {
  const KernleafApp({required this.library, super.key});

  final Library library;

  static ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2F5D50),
      brightness: brightness,
      surface: dark ? const Color(0xFF161B19) : const Color(0xFFF6F7F4),
    );
    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'Inter',
      sliderTheme: const SliderThemeData(showValueIndicator: ShowValueIndicator.never),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kernleaf',
    debugShowCheckedModeBanner: false,
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    home: LibraryScreen(library: library),
  );
}
