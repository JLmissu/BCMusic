import 'package:flutter/material.dart';

import 'app_config.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'backup_screen.dart';
import 'downloads_screen.dart';
import 'library_sort.dart' show foldForSort;
import 'models.dart';

enum _SettingsSection { all, appearance, playback, data, about }

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});
  final MusicController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  _SettingsSection _activeSection = _SettingsSection.all;
  double? _volume;
  double? _blur;
  double? _dim;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static String _fold(String input) => foldForSort(
    input
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim(),
  );

  bool _matches(String keywords) {
    final needle = _fold(_query);
    if (needle.isEmpty) return true;
    return _fold(keywords).contains(needle);
  }

  String _wallpaperLabel(String path) {
    if (path.isEmpty) return 'Chưa chọn ảnh nền';
    final segments = path.split(RegExp(r'[\\/]'));
    final last = segments.isNotEmpty ? segments.last : path;
    return last.isEmpty ? 'Ảnh nền tùy chỉnh' : last;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final prefs = widget.controller.snapshot.preferences;
      final palette = context.palette;
      final viewport = MediaQuery.sizeOf(context);
      final isLandscape = isLandscapeLayout(viewport);
      final volume = _volume ?? prefs.volume.toDouble();
      final blur = _blur ?? prefs.wallpaperBlur.toDouble();
      final dim = _dim ?? prefs.wallpaperDim.toDouble();
      final searching = _query.trim().isNotEmpty;

      bool showSection(_SettingsSection section) =>
          searching ||
          _activeSection == _SettingsSection.all ||
          _activeSection == section;

      // Match individual items so live search filters cleanly across sections.
      final matchBg = _matches(
        'che do nen background wallpaper hinh nen anh tuy chinh nen dong mo toi lop phu',
      );
      final matchZoom = _matches(
        'thu phong zoom ti le kich thuoc giao dien phan tram %',
      );
      final matchLight = _matches('giao dien sang toi theme light dark');
      final matchMotion = _matches('hieu ung song nhac dia xoay chuyen dong motion');
      final matchVolume = _matches('am luong volume tieng');
      final matchSpeed = _matches('toc do phat speed');
      final matchCrossfade = _matches('chuyen bai muot ma 5s crossfade');
      final matchQuality = _matches('chat luong tai xuong kbps offline download');
      final matchBackup = _matches('sao luu khoi phuc playlist backup');
      final matchStorage = _matches('dung luong ban tai storage downloads');
      final matchAbout = _matches('gioi thieu phien ban version bcmusic graphite');

      final showAppearance =
          showSection(_SettingsSection.appearance) &&
          (matchBg || matchZoom || matchLight || matchMotion);
      final showPlayback =
          showSection(_SettingsSection.playback) &&
          (matchVolume || matchSpeed || matchCrossfade);
      final showData =
          showSection(_SettingsSection.data) &&
          (matchQuality || matchBackup || matchStorage);
      final showAbout = showSection(_SettingsSection.about) && matchAbout;
      final hasAnyMatch = showAppearance || showPlayback || showData || showAbout;

      Widget buildSearchField() => TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Tìm trong cài đặt…',
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: palette.muted,
          ),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Xóa tìm kiếm',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
        ),
      );

      Widget buildSectionCard({
        required String title,
        required IconData icon,
        required List<Widget> children,
      }) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Theme(
          data: palette.customWallpaper
              ? Theme.of(context).copyWith(canvasColor: Colors.transparent)
              : Theme.of(context),
          child: Material(
            color: palette.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 17, color: palette.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: palette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: palette.border),
                      ),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ),
      );

      Widget buildValueBadge(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: palette.selection,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: palette.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: palette.text,
          ),
        ),
      );

      Widget buildBackgroundControl() {
        const modes = [
          ('dynamic', 'Nền động'),
          ('custom', 'Ảnh tùy chỉnh'),
          ('off', 'Tắt'),
        ];
        final isCustom = prefs.backgroundMode == 'custom';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Chế độ nền',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Đồng bộ nền động theo ảnh bài hát hoặc dùng ảnh độ phân giải cao từ máy.',
              style: TextStyle(fontSize: 11.5, color: palette.muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in modes)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(mode.$2),
                    backgroundColor: palette.tileSurface,
                    selectedColor: palette.selection,
                    surfaceTintColor: Colors.transparent,
                    side: BorderSide(
                      color: prefs.backgroundMode == mode.$1
                          ? palette.action.withValues(alpha: 0.45)
                          : palette.border,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: prefs.backgroundMode == mode.$1
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: prefs.backgroundMode == mode.$1
                          ? palette.action
                          : palette.text,
                    ),
                    selected: prefs.backgroundMode == mode.$1,
                    onSelected: (_) => widget.controller.updatePreferences({
                      'backgroundMode': mode.$1,
                    }),
                  ),
              ],
            ),
            if (isCustom) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.tileSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.wallpaper_rounded,
                          size: 18,
                          color: palette.muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _wallpaperLabel(prefs.wallpaperPath),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hỗ trợ ảnh độ phân giải cao (tối đa 30 MB).',
                      style: TextStyle(fontSize: 11, color: palette.muted),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: playButtonStyle(context),
                          onPressed: () =>
                              widget.controller.pickWallpaperImage(),
                          icon: const Icon(Icons.photo_library_outlined, size: 16),
                          label: Text(
                            prefs.hasCustomWallpaper
                                ? 'Đổi ảnh nền'
                                : 'Chọn ảnh từ máy',
                          ),
                        ),
                        if (prefs.hasCustomWallpaper)
                          OutlinedButton.icon(
                            onPressed: () =>
                                widget.controller.clearWallpaperImage(),
                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                            label: const Text('Xóa ảnh'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Độ mờ ảnh nền',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.text,
                            ),
                          ),
                        ),
                        buildValueBadge('${blur.round()} px'),
                      ],
                    ),
                    Slider(
                      value: blur.clamp(0, 40),
                      min: 0,
                      max: 40,
                      activeColor: palette.action,
                      inactiveColor: palette.border,
                      onChanged: (v) => setState(() => _blur = v),
                      onChangeEnd: (v) async {
                        await widget.controller.updatePreferences({
                          'wallpaperBlur': v.round(),
                        });
                        if (mounted) setState(() => _blur = null);
                      },
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Độ tối lớp phủ',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.text,
                            ),
                          ),
                        ),
                        buildValueBadge('${dim.round()}%'),
                      ],
                    ),
                    Slider(
                      value: dim.clamp(0, 80),
                      min: 0,
                      max: 80,
                      activeColor: palette.action,
                      inactiveColor: palette.border,
                      onChanged: (v) => setState(() => _dim = v),
                      onChangeEnd: (v) async {
                        await widget.controller.updatePreferences({
                          'wallpaperDim': v.round(),
                        });
                        if (mounted) setState(() => _dim = null);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      }

      Widget buildVolumeControl() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Âm lượng',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
              ),
              buildValueBadge('${volume.round()}%'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.volume_up_rounded, size: 20, color: palette.muted),
              Expanded(
                child: Slider(
                  value: volume.clamp(0, 100),
                  max: 100,
                  activeColor: palette.action,
                  inactiveColor: palette.border,
                  onChanged: (v) => setState(() => _volume = v),
                  onChangeEnd: (v) async {
                    await widget.controller.updatePreferences({
                      'volume': v.round(),
                    });
                    if (mounted) setState(() => _volume = null);
                  },
                ),
              ),
            ],
          ),
        ],
      );

      Widget buildSpeedControl() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tốc độ phát',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final speed in AppPreferences.speeds)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(playbackSpeedLabel(speed)),
                  backgroundColor: palette.tileSurface,
                  selectedColor: palette.selection,
                  surfaceTintColor: Colors.transparent,
                  side: BorderSide(
                    color: prefs.speed == speed
                        ? palette.action.withValues(alpha: 0.45)
                        : palette.border,
                  ),
                  labelStyle: TextStyle(
                    color: prefs.speed == speed ? palette.action : palette.text,
                    fontWeight: prefs.speed == speed
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                  selected: prefs.speed == speed,
                  onSelected: (_) =>
                      widget.controller.updatePreferences({'speed': speed}),
                ),
            ],
          ),
        ],
      );

      Widget buildCrossfadeControl() => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chuyển bài mượt mà 5s',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  prefs.crossfade
                      ? 'Giảm âm cuối bài, tăng âm đầu bài'
                      : 'Làm dịu khoảng chuyển giữa hai bài',
                  style: TextStyle(fontSize: 11.5, color: palette.muted),
                ),
              ],
            ),
          ),
          Switch(
            value: prefs.crossfade,
            activeThumbColor: palette.onAction,
            activeTrackColor: palette.action,
            onChanged: (value) =>
                widget.controller.updatePreferences({'crossfade': value}),
          ),
        ],
      );

      Widget buildQualityControl() {
        const qualityOptions = [
          ('economy', 'Tiết kiệm', '~64 kbps'),
          ('standard', 'Tiêu chuẩn', '~128 kbps'),
          ('high', 'Chất lượng cao', '~160 kbps'),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chất lượng tải xuống',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Áp dụng cho các bài hát tải về nghe offline.',
              style: TextStyle(fontSize: 11.5, color: palette.muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final q in qualityOptions)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => widget.controller.updatePreferences({
                      'downloadQuality': q.$1,
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 14,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: prefs.downloadQuality == q.$1
                            ? palette.selection
                            : palette.surface,
                        border: Border.all(
                          color: prefs.downloadQuality == q.$1
                              ? palette.action.withValues(alpha: 0.45)
                              : palette.border,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            q.$2,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: prefs.downloadQuality == q.$1
                                  ? palette.action
                                  : palette.text,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            q.$3,
                            style: TextStyle(
                              fontSize: 10,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      }

      Widget buildZoomControl() {
        const presets = [80, 90, 100, 110];
        final currentScale = prefs.uiScale;
        void setScale(int next) {
          final clamped = next.clamp(
            AppPreferences.minUiScale,
            AppPreferences.maxUiScale,
          );
          if (clamped == currentScale) return;
          widget.controller.updatePreferences({'uiScale': clamped});
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Thu phóng giao diện',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                buildValueBadge('$currentScale%'),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: currentScale > AppPreferences.minUiScale
                      ? () => setScale(currentScale - AppPreferences.uiScaleStep)
                      : null,
                  child: const Icon(Icons.remove_rounded, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Theme(
                    data: palette.customWallpaper
                        ? Theme.of(context).copyWith(
                            canvasColor: Colors.transparent,
                            colorScheme: Theme.of(context).colorScheme.copyWith(
                              surface: Colors.transparent,
                            ),
                          )
                        : Theme.of(context),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final preset in presets)
                          ChoiceChip(
                            showCheckmark: false,
                            label: Text('$preset%'),
                            backgroundColor: palette.tileSurface,
                            selectedColor: palette.selection,
                            surfaceTintColor: Colors.transparent,
                          side: BorderSide(
                            color: currentScale == preset
                                ? palette.action.withValues(alpha: 0.45)
                                : palette.border,
                          ),
                          labelStyle: TextStyle(
                            fontSize: 11.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            fontWeight: currentScale == preset
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: currentScale == preset
                                ? palette.action
                                : palette.text,
                          ),
                            selected: currentScale == preset,
                            onSelected: (_) => setScale(preset),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: currentScale < AppPreferences.maxUiScale
                      ? () => setScale(currentScale + AppPreferences.uiScaleStep)
                      : null,
                  child: const Icon(Icons.add_rounded, size: 18),
                ),
              ],
            ),
          ],
        );
      }

      final sectionsContent = <Widget>[
        if (!hasAnyMatch)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: palette.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              children: [
                Icon(Icons.search_off_rounded, size: 32, color: palette.muted),
                const SizedBox(height: 10),
                Text(
                  'Không tìm thấy mục cài đặt phù hợp.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                  child: const Text('Xóa tìm kiếm'),
                ),
              ],
            ),
          ),
        if (showPlayback)
          buildSectionCard(
            title: 'Phát nhạc',
            icon: Icons.tune_rounded,
            children: [
              if (matchVolume) buildVolumeControl(),
              if (matchSpeed) buildSpeedControl(),
              if (matchCrossfade) buildCrossfadeControl(),
            ],
          ),
        if (showAppearance)
          buildSectionCard(
            title: 'Giao diện & Hình nền',
            icon: Icons.palette_outlined,
            children: [
              if (matchBg) buildBackgroundControl(),
              if (matchZoom) buildZoomControl(),
              if (matchLight)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Giao diện sáng',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  subtitle: Text(
                    'Chuyển giữa nền tối Graphite và nền sáng',
                    style: TextStyle(fontSize: 11.5, color: palette.muted),
                  ),
                  activeThumbColor: palette.onAction,
                  activeTrackColor: palette.action,
                  value: prefs.light,
                  onChanged: (value) =>
                      widget.controller.updatePreferences({'light': value}),
                ),
              if (matchMotion)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Hiệu ứng sóng nhạc',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  subtitle: Text(
                    'Hiển thị đĩa xoay và sóng nhạc trên Trang chủ',
                    style: TextStyle(fontSize: 11.5, color: palette.muted),
                  ),
                  activeThumbColor: palette.onAction,
                  activeTrackColor: palette.action,
                  value: prefs.motion,
                  onChanged: (value) =>
                      widget.controller.updatePreferences({'motion': value}),
                ),
            ],
          ),
        if (showData)
          buildSectionCard(
            title: 'Tải xuống & Dữ liệu',
            icon: Icons.folder_outlined,
            children: [
              if (matchQuality) buildQualityControl(),
              if (matchBackup)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.backup_outlined, color: palette.muted),
                  title: Text(
                    'Sao lưu & khôi phục playlist',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  subtitle: Text(
                    'Playlist chỉ lưu trên máy này. Sao lưu để chuyển sang máy khác.',
                    style: TextStyle(fontSize: 11.5, color: palette.muted),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: palette.muted),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PlaylistBackupScreen(controller: widget.controller),
                    ),
                  ),
                ),
              if (matchStorage)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.storage_rounded, color: palette.muted),
                  title: Text(
                    'Dung lượng & bản tải',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  subtitle: Text(
                    'Xem bài đã tải, xóa bản không cần và thử lại bản lỗi.',
                    style: TextStyle(fontSize: 11.5, color: palette.muted),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: palette.muted),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          DownloadsScreen(controller: widget.controller),
                    ),
                  ),
                ),
            ],
          ),
        if (showAbout)
          buildSectionCard(
            title: 'Giới thiệu',
            icon: Icons.info_outline_rounded,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'BCMusic',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: palette.text,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Phiên bản ${BCMusicConfig.appVersion} · Graphite',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: palette.muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
      ];

      if (isLandscape) {
        const navItems = [
          (_SettingsSection.all, Icons.apps_rounded, 'Tất cả'),
          (_SettingsSection.appearance, Icons.palette_outlined, 'Giao diện'),
          (_SettingsSection.playback, Icons.tune_rounded, 'Phát nhạc'),
          (_SettingsSection.data, Icons.folder_outlined, 'Dữ liệu'),
          (_SettingsSection.about, Icons.info_outline_rounded, 'Giới thiệu'),
        ];
        return SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 224,
                decoration: BoxDecoration(
                  border: Border(right: BorderSide(color: palette.border)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 14, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Cài đặt',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: palette.text,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Đóng',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      buildSearchField(),
                      const SizedBox(height: 12),
                      for (final item in navItems)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                setState(() => _activeSection = item.$1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: !searching && _activeSection == item.$1
                                    ? palette.selection
                                    : Colors.transparent,
                                border: Border.all(
                                  color: !searching && _activeSection == item.$1
                                      ? palette.border
                                      : Colors.transparent,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    item.$2,
                                    size: 16,
                                    color:
                                        !searching && _activeSection == item.$1
                                        ? palette.action
                                        : palette.muted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      item.$3,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight:
                                            !searching &&
                                                _activeSection == item.$1
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color:
                                            !searching &&
                                                _activeSection == item.$1
                                            ? palette.action
                                            : palette.text,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: sectionsContent,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      // Portrait: outer SingleChildScrollView stays the first Scrollable descendant.
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cài đặt',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tùy chỉnh giao diện, hình nền và chất lượng phát.',
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              buildSearchField(),
              const SizedBox(height: 16),
              ...sectionsContent,
            ],
          ),
        ),
      );
    },
  );
}
