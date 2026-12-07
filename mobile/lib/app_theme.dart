import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';
import 'platform_io.dart';

class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.raised,
    required this.border,
    required this.text,
    required this.muted,
    required this.action,
    required this.onAction,
    required this.selection,
    this.customWallpaper = false,
  });

  final Color background,
      surface,
      raised,
      border,
      text,
      muted,
      action,
      onAction,
      selection;
  final bool customWallpaper;

  bool get _isLight => background.computeLuminance() > 0.5;

  LinearGradient get surfaceGradient {
    if (!customWallpaper) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [surface, raised],
      );
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: _isLight
          ? [surface.withValues(alpha: 0.58), raised.withValues(alpha: 0.68)]
          : const [Color(0x4d14151a), Color(0x630b0c10)],
    );
  }

  Color get tileSurface {
    if (_isLight) {
      return customWallpaper ? surface.withValues(alpha: 0.56) : surface;
    }
    return customWallpaper ? const Color(0x4d14151a) : const Color(0xa814151a);
  }

  Color get railSurface {
    if (_isLight) {
      return surface.withValues(alpha: customWallpaper ? 0.44 : 0.78);
    }
    return customWallpaper ? const Color(0x4d0b0c10) : const Color(0xb80b0c10);
  }

  Color get dockSurface {
    if (_isLight) {
      return surface.withValues(alpha: customWallpaper ? 0.62 : 0.92);
    }
    return customWallpaper ? const Color(0x660b0c10) : const Color(0xeb0b0c10);
  }

  Color get cardSurface =>
      raised.withValues(alpha: customWallpaper ? 0.40 : 0.72);

  // Monochrome Graphite palette synced with BCMusic web
  static const dark = AppPalette(
    background: Color(0xff09090b),
    surface: Color(0xff141418),
    raised: Color(0xff1d1e24),
    border: Color(0x22ffffff),
    text: Color(0xfffafafa),
    muted: Color(0xffa1a1aa),
    action: Color(0xffffffff),
    onAction: Color(0xff09090b),
    selection: Color(0x28ffffff),
  );

  static const darkGlass = AppPalette(
    background: Color(0xff09090b),
    surface: Color(0xff141418),
    raised: Color(0xff1d1e24),
    border: Color(0x2effffff),
    text: Color(0xfffafafa),
    muted: Color(0xffd4d4d8),
    action: Color(0xffffffff),
    onAction: Color(0xff09090b),
    selection: Color(0x33ffffff),
    customWallpaper: true,
  );

  static const light = AppPalette(
    background: Color(0xfffafafa),
    surface: Colors.white,
    raised: Color(0xfff1f1f4),
    border: Color(0x2018181b),
    text: Color(0xff111113),
    muted: Color(0xff52525b),
    action: Color(0xff111113),
    onAction: Colors.white,
    selection: Color(0xffe4e4e7),
  );

  static const lightGlass = AppPalette(
    background: Color(0xfffafafa),
    surface: Colors.white,
    raised: Color(0xfff1f1f4),
    border: Color(0x2818181b),
    text: Color(0xff111113),
    muted: Color(0xff3f3f46),
    action: Color(0xff111113),
    onAction: Colors.white,
    selection: Color(0xb8e4e4e7),
    customWallpaper: true,
  );

  @override
  AppPalette copyWith({bool? customWallpaper}) => AppPalette(
    background: background,
    surface: surface,
    raised: raised,
    border: border,
    text: text,
    muted: muted,
    action: action,
    onAction: onAction,
    selection: selection,
    customWallpaper: customWallpaper ?? this.customWallpaper,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return t < 0.5 ? this : other;
  }
}

extension BCMusicPalette on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ??
      (Theme.of(this).brightness == Brightness.light
          ? AppPalette.light
          : AppPalette.dark);
}

ButtonStyle playButtonStyle(BuildContext context) {
  final isLight = Theme.of(context).brightness == Brightness.light;
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return null;
      return isLight ? const Color(0xff111113) : Colors.white;
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return null;
      return isLight ? Colors.white : const Color(0xff09090b);
    }),
    overlayColor: const WidgetStatePropertyAll(Color(0x24ffffff)),
    elevation: const WidgetStatePropertyAll(0),
    shape: const WidgetStatePropertyAll(StadiumBorder()),
  );
}

ThemeData bcmusicTheme({bool light = false, bool customWallpaper = false}) {
  final colors = light
      ? (customWallpaper ? AppPalette.lightGlass : AppPalette.light)
      : (customWallpaper ? AppPalette.darkGlass : AppPalette.dark);
  final brightness = light ? Brightness.light : Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    extensions: [colors],
    fontFamily: 'BeVietnamPro',
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.action,
      brightness: brightness,
    ).copyWith(
      primary: colors.action,
      onPrimary: colors.onAction,
      surface: colors.surface,
      onSurface: colors.text,
      onSurfaceVariant: colors.muted,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      foregroundColor: colors.text,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: light ? Brightness.dark : Brightness.light,
        statusBarBrightness: light ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            light ? Brightness.dark : Brightness.light,
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surface.withValues(alpha: customWallpaper ? 0.38 : 0.76),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: light ? colors.surface : const Color(0xff111216),
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.border),
      ),
    ),
    dividerColor: colors.border,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.raised.withValues(alpha: customWallpaper ? 0.42 : 0.72),
      hintStyle: TextStyle(color: colors.muted, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: light ? const Color(0x70111113) : const Color(0x88ffffff),
          width: 1.2,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.action,
        foregroundColor: colors.onAction,
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: 'BeVietnamPro',
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        side: BorderSide(color: colors.border),
        shape: const StadiumBorder(),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: light
          ? colors.raised.withValues(alpha: customWallpaper ? 0.56 : 1.0)
          : (customWallpaper
                ? const Color(0x5214151a)
                : const Color(0xb314151a)),
      selectedColor: colors.selection,
      side: BorderSide(color: colors.border),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        fontFamily: 'BeVietnamPro',
        color: colors.muted,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: 'BeVietnamPro',
        color: colors.text,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      checkmarkColor: colors.action,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: colors.selection,
      height: 70,
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _GlassSlideFadeTransitionsBuilder(),
        TargetPlatform.iOS: _GlassSlideFadeTransitionsBuilder(),
        TargetPlatform.windows: _GlassSlideFadeTransitionsBuilder(),
        TargetPlatform.macOS: _GlassSlideFadeTransitionsBuilder(),
        TargetPlatform.linux: _GlassSlideFadeTransitionsBuilder(),
        TargetPlatform.fuchsia: _GlassSlideFadeTransitionsBuilder(),
      },
    ),
  );
}

class _GlassSlideFadeTransitionsBuilder extends PageTransitionsBuilder {
  const _GlassSlideFadeTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 230);

  static final _enterSlide = Tween<Offset>(
    begin: const Offset(0.22, 0),
    end: Offset.zero,
  );

  static final _enterFade = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).chain(CurveTween(curve: const Interval(0.0, 0.45)));

  static final _exitSlide = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-0.05, 0),
  );

  static final _exitDim = Tween<double>(
    begin: 0.0,
    end: 0.20,
  );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return _SymmetricThemeCurve(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      builder: (context, primaryCurved, secondaryCurved) {
        final primarySlide = _enterSlide.animate(primaryCurved);
        final primaryFade = _enterFade.animate(primaryCurved);
        final secondarySlide = _exitSlide.animate(secondaryCurved);
        final secondaryDim = _exitDim.animate(secondaryCurved);

        final incoming = route.opaque
            ? FadeTransition(
                opacity: primaryFade,
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: child,
                ),
              )
            : FadeTransition(opacity: primaryFade, child: child);

        return SlideTransition(
          position: secondarySlide,
          child: AnimatedBuilder(
            animation: secondaryDim,
            builder: (context, inner) {
              final dimAlpha = secondaryDim.value;
              return DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: dimAlpha > 0
                    ? BoxDecoration(
                        color: Colors.black.withValues(alpha: dimAlpha),
                      )
                    : const BoxDecoration(),
                child: inner,
              );
            },
            child: SlideTransition(
              position: primarySlide,
              child: incoming,
            ),
          ),
        );
      },
    );
  }
}

class _SymmetricThemeCurve extends StatefulWidget {
  const _SymmetricThemeCurve({
    required this.animation,
    required this.secondaryAnimation,
    required this.builder,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget Function(
    BuildContext context,
    Animation<double> primaryCurved,
    Animation<double> secondaryCurved,
  ) builder;

  @override
  State<_SymmetricThemeCurve> createState() => _SymmetricThemeCurveState();
}

class _SymmetricThemeCurveState extends State<_SymmetricThemeCurve> {
  late CurvedAnimation _primary;
  late CurvedAnimation _secondary;

  @override
  void initState() {
    super.initState();
    _primary = _make(widget.animation);
    _secondary = _make(widget.secondaryAnimation);
  }

  CurvedAnimation _make(Animation<double> parent) => CurvedAnimation(
    parent: parent,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeOutCubic.flipped,
  );

  @override
  void didUpdateWidget(covariant _SymmetricThemeCurve oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation) {
      _primary.dispose();
      _primary = _make(widget.animation);
    }
    if (widget.secondaryAnimation != oldWidget.secondaryAnimation) {
      _secondary.dispose();
      _secondary = _make(widget.secondaryAnimation);
    }
  }

  @override
  void dispose() {
    _primary.dispose();
    _secondary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _primary, _secondary);
}

/// Tái tạo class `.glass` trong index.css
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    super.key,
    required this.child,
    this.borderRadius = 18,
    this.padding,
    this.margin,
    this.blur = 0,
    this.gradient,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blur;
  final Gradient? gradient;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    final palette = context.palette;
    final resolvedGradient =
        gradient ??
        ((light || palette.customWallpaper)
            ? palette.surfaceGradient
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xd9191a20),
                  Color(0xe8111217),
                  Color(0xee15161c),
                ],
              ));
    final resolvedBorder =
        borderColor ?? (light || palette.customWallpaper ? palette.border : const Color(0x22ffffff));
    final content = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: resolvedGradient,
            border: Border.all(color: resolvedBorder),
          ),
          child: child,
        ),
      ),
    );
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: light ? const Color(0x14000000) : const Color(0x33000000),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: blur > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: content,
              )
            : content,
      ),
    );
  }
}

/// Global Dynamic Background & Custom Wallpaper layer shared across AppShell and NowPlaying.
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({
    super.key,
    required this.preferences,
    this.artworkPath,
    this.artworkUrl,
    this.forPlayer = false,
  });

  final AppPreferences preferences;
  final String? artworkPath;
  final String? artworkUrl;
  final bool forPlayer;

  static Widget? _dynamicArtwork(String? path, String? url) {
    final local = localArtwork(
      path,
      cacheWidth: 96,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    if (local != null) return local;
    if (url == null || url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    final allowed =
        uri != null &&
        uri.scheme == 'https' &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443) &&
        (uri.host == 'i.ytimg.com' ||
            uri.host == 'img.youtube.com' ||
            uri.host.endsWith('.sndcdn.com'));
    if (!allowed) return null;
    return Image.network(
      uri.toString(),
      cacheWidth: 96,
      gaplessPlayback: true,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final light = !forPlayer && Theme.of(context).brightness == Brightness.light;
    final baseColor = light ? AppPalette.light.background : AppPalette.dark.background;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final mode = preferences.backgroundMode;

    if (mode == 'off') {
      return ColoredBox(color: baseColor, child: const SizedBox.expand());
    }

    if (preferences.hasCustomWallpaper) {
      final wallpaper = localArtwork(
        preferences.wallpaperPath,
        cacheWidth: 1600,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => ColoredBox(color: baseColor),
      );
      if (wallpaper != null) {
        final blur = preferences.wallpaperBlur.toDouble();
        final dimAlpha = (preferences.wallpaperDim / 100.0).clamp(0.0, 0.85);
        Widget visual = SizedBox.expand(child: wallpaper);
        if (blur > 0) {
          visual = RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: blur,
                sigmaY: blur,
                tileMode: TileMode.mirror,
              ),
              child: Transform.scale(
                scale: 1.0 + blur * 0.004,
                child: visual,
              ),
            ),
          );
        }
        return ColoredBox(
          color: baseColor,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(child: visual),
              if (dimAlpha > 0)
                ColoredBox(
                  color: (light ? Colors.white : Colors.black).withValues(
                    alpha: light ? (dimAlpha * 0.85) : dimAlpha,
                  ),
                ),
            ],
          ),
        );
      }
    }

    // Dynamic album-art backdrop (preserves RepaintBoundary + sigma 24 + cacheWidth 96 smoothness contract)
    final image = _dynamicArtwork(artworkPath, artworkUrl);
    final dynamicLayer = image == null
        ? const SizedBox.expand()
        : RepaintBoundary(
            child: SizedBox.expand(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 24,
                  sigmaY: 24,
                  tileMode: TileMode.mirror,
                ),
                child: Transform.scale(
                  scale: 1.25,
                  child: Opacity(opacity: forPlayer ? 0.72 : 0.48, child: image),
                ),
              ),
            ),
          );

    return ColoredBox(
      color: baseColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: AnimatedSwitcher(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 600),
              child: KeyedSubtree(
                key: ValueKey(artworkPath ?? artworkUrl ?? 'empty'),
                child: dynamicLayer,
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: light
                    ? const [Color(0xccf7f7f9), Color(0xebfafafa)]
                    : forPlayer
                        ? const [
                            Color(0x4a09090b),
                            Color(0x8809090b),
                            Color(0xc809090b),
                          ]
                        : const [
                            Color(0x7809090b),
                            Color(0xa809090b),
                            Color(0xd909090b),
                          ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Breakpoint shared by AppShell, SettingsScreen, and Now Playing.
/// Activates the 2-column web layout on landscape phones/tablets while keeping
/// square-ish desktop/test viewports (like 800x600) in portrait layout.
bool isLandscapeLayout(Size viewport) =>
    viewport.width >= 600 &&
    viewport.height > 0 &&
    viewport.width / viewport.height >= 1.45;

/// Material 3 Medium/Expanded window size class for NavigationRail (covers
/// both landscape phones and portrait tablets >= 600dp).
bool usesNavigationRail(Size viewport) => viewport.width >= 600;

/// Biểu tượng sóng nhạc Equalizer giống `<Eq />`
class EqualizerBars extends StatelessWidget {
  const EqualizerBars({
    super.key,
    this.active = true,
    this.color = const Color(0xffffffff),
    this.size = 18,
  });

  final bool active;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    const heights = [0.4, 0.85, 1.0, 0.55, 0.78];
    return SizedBox(
      width: size,
      height: size,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final h in heights)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 2.2,
              height: size * (active ? h : 0.35),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }
}
