import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_controller.dart';
import 'app_shell.dart';
import 'app_theme.dart';
import 'discovery.dart';
import 'platform_bridge.dart';
import 'splash_overlay.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(
      'assets/licenses/NewPipeExtractor-GPL-3.0.txt',
    );
    yield LicenseEntryWithLineBreaks(['NewPipeExtractor'], text);
  });
  final controller = MusicController(AndroidMusicPlatform());
  final discovery = DiscoveryController(WebsiteDiscoveryRepository());
  unawaited(controller.initialize());
  runApp(
    BCMusicApp(
      controller: controller,
      discovery: discovery,
      showSplash: true,
    ),
  );
}

class BCMusicApp extends StatelessWidget {
  const BCMusicApp({
    super.key,
    required this.controller,
    required this.discovery,
    this.textScaler,
    this.phonePreview = false,
    this.showSplash = false,
  });
  final MusicController controller;
  final DiscoveryController discovery;
  final TextScaler? textScaler;
  final bool phonePreview;
  final bool showSplash;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<({bool light, bool customWallpaper, int uiScale})>(
        valueListenable: controller.appearance,
        builder: (context, appearance, child) {
          final light = appearance.light;
          final scale =
              appearance.uiScale.clamp(75, 125).toDouble() / 100.0;
          return MaterialApp(
            title: 'BCMusic',
            debugShowCheckedModeBanner: false,
            theme: bcmusicTheme(
              light: light,
              customWallpaper: appearance.customWallpaper,
            ),
            builder: (context, child) {
              final media = MediaQuery.of(context);
              final scaler = textScaler ?? media.textScaler;

              Widget applyZoom(Widget content, Size viewportSize) {
                if (scale == 1.0 ||
                    viewportSize.width <= 0 ||
                    viewportSize.height <= 0) {
                  return MediaQuery(
                    data: media.copyWith(
                      size: viewportSize,
                      textScaler: scaler,
                    ),
                    child: content,
                  );
                }
                final scaledMedia = media.copyWith(
                  size: Size(
                    viewportSize.width / scale,
                    viewportSize.height / scale,
                  ),
                  devicePixelRatio: media.devicePixelRatio * scale,
                  padding: media.padding / scale,
                  viewPadding: media.viewPadding / scale,
                  viewInsets: media.viewInsets / scale,
                  systemGestureInsets: media.systemGestureInsets / scale,
                  textScaler: scaler,
                );
                return FittedBox(
                  fit: BoxFit.fill,
                  child: SizedBox(
                    width: viewportSize.width / scale,
                    height: viewportSize.height / scale,
                    child: MediaQuery(data: scaledMedia, child: content),
                  ),
                );
              }

              if (!phonePreview || media.size.width <= 460) {
                return applyZoom(child!, media.size);
              }
              final width =
                  (media.size.height * .474).clamp(320.0, 440.0).toDouble();
              return ColoredBox(
                color: const Color(0xff07080d),
                child: Center(
                  child: Container(
                    width: width,
                    height: media.size.height,
                    decoration: BoxDecoration(
                      border: Border.symmetric(
                        vertical: BorderSide(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x66000000),
                          blurRadius: 40,
                        ),
                      ],
                    ),
                    child: ClipRect(
                      child: applyZoom(
                        child!,
                        Size(width, media.size.height),
                      ),
                    ),
                  ),
                ),
              );
            },
            home: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness:
                    light ? Brightness.dark : Brightness.light,
                statusBarBrightness: light ? Brightness.light : Brightness.dark,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarIconBrightness:
                    light ? Brightness.dark : Brightness.light,
              ),
              child: SplashOverlay(
                enabled: showSplash,
                child: AppShell(controller: controller, discovery: discovery),
              ),
            ),
          );
        },
      );
}