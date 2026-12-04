import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/storage_service.dart';
import 'screens/home_screen.dart';

class NSHAssistantApp extends StatefulWidget {
  final StorageService storage;

  const NSHAssistantApp({super.key, required this.storage});

  @override
  State<NSHAssistantApp> createState() => _NSHAssistantAppState();
}

class _NSHAssistantAppState extends State<NSHAssistantApp> {
  late ThemeVibe _currentVibe;
  late AppFontStyle _currentFont;
  late double _fontSizeScale;
  late ChecklistDisplayMode _checklistDisplayMode;

  @override
  void initState() {
    super.initState();
    _currentVibe = widget.storage.loadThemeVibe();
    _currentFont = widget.storage.loadFontStyle();
    _fontSizeScale = widget.storage.loadFontSizeScale();
    _checklistDisplayMode = widget.storage.loadChecklistDisplayMode();
  }

  void _updateThemeVibe(ThemeVibe vibe) {
    setState(() => _currentVibe = vibe);
    widget.storage.saveThemeVibe(vibe);
  }

  void _updateFontStyle(AppFontStyle font) {
    setState(() => _currentFont = font);
    widget.storage.saveFontStyle(font);
  }

  void _updateFontSizeScale(double scale) {
    setState(() => _fontSizeScale = scale);
    widget.storage.saveFontSizeScale(scale);
  }

  void _updateChecklistDisplayMode(ChecklistDisplayMode mode) {
    setState(() => _checklistDisplayMode = mode);
    widget.storage.saveChecklistDisplayMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NSH Pulse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.createTheme(_currentVibe, _currentFont),
      builder: (context, child) {
        final mediaQueryData = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQueryData.copyWith(
            textScaler: TextScaler.linear(_fontSizeScale),
          ),
          child: child!,
        );
      },
      home: HomeScreen(
        storage: widget.storage,
        currentVibe: _currentVibe,
        currentFont: _currentFont,
        fontSizeScale: _fontSizeScale,
        checklistDisplayMode: _checklistDisplayMode,
        onSelectVibe: _updateThemeVibe,
        onSelectFont: _updateFontStyle,
        onSelectFontSizeScale: _updateFontSizeScale,
        onSelectChecklistDisplayMode: _updateChecklistDisplayMode,
      ),
    );
  }
}
