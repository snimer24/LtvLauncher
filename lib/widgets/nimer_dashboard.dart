// NimerFamily Midnight Glass dashboard. GPL-3.0-or-later.
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flauncher/actions.dart';
import 'package:flauncher/models/app.dart';
import 'package:flauncher/providers/apps_service.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flauncher/providers/wallpaper_service.dart';
import 'package:flauncher/providers/watch_next_service.dart';
import 'package:flauncher/providers/weather_service.dart';
import 'package:flauncher/providers/tv_inputs_service.dart';
import 'package:flauncher/models/tv_input.dart';
import 'package:flauncher/widgets/continue_watching_row.dart';
import 'package:flauncher/widgets/date_time_widget.dart';
import 'package:flauncher/widgets/nimer_family_tools.dart';
import 'package:flauncher/widgets/settings/settings_panel.dart';
import 'package:flauncher/widgets/settings/inputs_panel.dart';

const nimerDefaultFavorites = <String>[
  'com.netflix.ninja', 'com.google.android.youtube.tv', 'com.hulu.livingroomplus',
  'com.amazon.amazonvideo.livingroom', 'com.disney.disneyplus',
  'com.apple.atve.androidtv.appletv', 'com.peacocktv.peacockandroid',
  'com.google.android.youtube.tvunplugged',
];

/// Only known streaming favorites populate Home; never fill the dock with utilities.
List<App> nimerFavorites(List<App> apps, List<String> ids) {
  final byId = {for (final a in apps) if (!a.hidden) a.packageName: a};
  return ids.toSet().where(byId.containsKey).take(8).map((id) => byId[id]!).toList();
}

class NimerDashboard extends StatefulWidget {
  const NimerDashboard({super.key});
  @override
  State<NimerDashboard> createState() => _NimerDashboardState();
}

class _NimerDashboardState extends State<NimerDashboard> {
  String _page = 'Home';
  List<String> _favoriteIds = List.of(nimerDefaultFavorites);
  final _settingsFocus = FocusNode(debugLabel: 'Nimer settings');
  final _homeFocus = FocusNode(debugLabel: 'Nimer Home');
  final _bodyFocus = FocusScopeNode(debugLabel: 'Nimer content');
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _restoreFavorites();
  }

  Future<void> _restoreFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _favoriteIds = prefs.getStringList('nimer_v2_favorites') ?? List.of(nimerDefaultFavorites));
  }

  @override
  void dispose() {
    _settingsFocus.dispose();
    _homeFocus.dispose();
    _bodyFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _go(String page) {
    if (_page == page) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _page = page);
  }

  Future<void> _editFavorites(List<App> apps) async {
    final selected = List<String>.of(_favoriteIds.where((id) => apps.any((a) => a.packageName == id)));
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) => AlertDialog(
        title: Text('Choose favorites (' + selected.length.toString() + '/8)'),
        content: SizedBox(width: 440, height: 300, child: ListView.builder(
          itemCount: apps.length,
          itemBuilder: (_, index) {
            final app = apps[index];
            final on = selected.contains(app.packageName);
            return CheckboxListTile(
              autofocus: index == 0,
              value: on,
              title: Text(app.name),
              onChanged: (on || selected.length < 8) ? (value) => setLocal(() {
                if (value == true) { selected.add(app.packageName); }
                else { selected.remove(app.packageName); }
              }) : null,
            );
          },
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Save')),
        ],
      )),
    );
    if (result == null || !mounted) return;
    setState(() => _favoriteIds = result);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('nimer_v2_favorites', result);
  }

  void _openSettings() => SettingsPanel.show(context);
  void _openInputs() => showDialog<void>(context: context, builder: (_) => const InputsPanel());

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: <Type, Action<Intent>>{
        MoveFocusToSettingsIntent: CallbackAction<MoveFocusToSettingsIntent>(onInvoke: (_) { _settingsFocus.requestFocus(); return null; }),
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF080D16),
        body: Stack(fit: StackFit.expand, children: [
          const RepaintBoundary(child: _MidnightBackground()),
          SafeArea(
            child: LayoutBuilder(builder: (context, bounds) {
              final scale = (bounds.maxWidth / 960).clamp(0.65, 2.2).toDouble();
              return Padding(
                padding: EdgeInsets.fromLTRB(38 * scale, 10 * scale, 38 * scale, 10 * scale),
                child: Column(children: [
                  _header(scale),
                  SizedBox(height: 10 * scale),
                  Expanded(
                    child: FocusScope(
                      node: _bodyFocus,
                      child: Consumer<AppsService>(builder: (context, service, _) {
                        if (!service.initialized) return const Center(child: CircularProgressIndicator());
                        final apps = service.applications.where((a) => !a.hidden && !a.packageName.startsWith('com.nimerfamily.tv')).toList();
                        switch (_page) {
                          case 'Sports': return _sports(scale);
                          case 'Gaming': return _gaming(scale);
                          case 'Apps': return _library(apps, scale);
                          case 'Watch': return _watch(scale);
                          default: return _home(nimerFavorites(apps, _favoriteIds), apps, scale);
                        }
                      }),
                    ),
                  ),
                ]),
              );
            }),
          ),
        ]),
      ),
    );
  }

  Widget _header(double s) => Row(children: [
    Text('NimerFamily', style: TextStyle(fontSize: 22*s, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
    const Spacer(),
    for (final tab in ['Home', 'Sports', 'Gaming', 'Apps'])
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 3*s),
        child: _GlassButton(
          focusNode: tab == 'Home' ? _homeFocus : null,
          selected: _page == tab || (tab == 'Home' && _page == 'Watch'),
          padding: EdgeInsets.symmetric(horizontal: 15*s, vertical: 8*s),
          onPressed: () => _go(tab),
          child: Text(tab, style: TextStyle(fontSize: 13*s, fontWeight: FontWeight.w600)),
        ),
      ),
    const Spacer(),
    _GlassButton(
      focusNode: _settingsFocus,
      padding: EdgeInsets.all(8*s),
      onPressed: _openSettings,
      child: Icon(Icons.settings_outlined, size: 19*s),
    ),
    SizedBox(width: 12*s),
    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      DateTimeWidget('h:mm a', animate: false, textStyle: TextStyle(fontSize: 18*s, fontWeight: FontWeight.w500)),
      DateTimeWidget('EEE, MMM d', animate: false, updateInterval: const Duration(minutes: 1), textStyle: TextStyle(fontSize: 10*s, color: Colors.white70)),
    ]),
  ]);

  Widget _home(List<App> favorites, List<App> apps, double s) {
    final watch = context.watch<WatchNextService>();
    final settings = context.watch<SettingsService>();
    final hasWatch = watch.hasPermission && watch.programs.any((p) =>
      !settings.hiddenWatchNextProgramIds.contains(p.id.toString()) &&
      !settings.hiddenWatchNextPackages.contains(p.packageName) &&
      context.read<AppsService>().getApp(p.packageName)?.hidden != true);
    return ListView(
      key: const PageStorageKey('nimerHome'),
      controller: _scroll,
      padding: EdgeInsets.only(top: 4*s, bottom: 10*s),
      children: [
        SizedBox(
          height: 208*s,
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('YOUR EVENING STARTS HERE', style: TextStyle(color: const Color(0xFFC4D5EA), fontSize: 11*s, letterSpacing: 2.2*s, fontWeight: FontWeight.w500)),
                SizedBox(height: 9*s),
                Text('Welcome home.', style: TextStyle(fontSize: 43*s, height: 1.06, fontWeight: FontWeight.w600, letterSpacing: -1.6*s)),
                SizedBox(height: 9*s),
                Text('Stream. Play. Unwind.', style: TextStyle(color: Colors.white70, fontSize: 16*s)),
                SizedBox(height: 16*s),
                Row(children: [
                  _GlassButton(
                    autofocus: true,
                    selected: true,
                    onPressed: () {
                      if (hasWatch && settings.showContinueWatching) { _go('Watch'); }
                      else if (favorites.isNotEmpty) { context.read<AppsService>().launchApp(favorites.first); }
                      else { _go('Apps'); }
                    },
                    padding: EdgeInsets.symmetric(horizontal: 16*s, vertical: 9*s),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.play_arrow_rounded, size: 17*s), SizedBox(width: 5*s),
                      Text('Start watching', style: TextStyle(fontSize: 13*s, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  SizedBox(width: 10*s),
                  _GlassButton(onPressed: () => _go('Sports'), padding: EdgeInsets.symmetric(horizontal: 15*s, vertical: 9*s),
                    child: Text('Live sports', style: TextStyle(fontSize: 13*s, fontWeight: FontWeight.w500))),
                ]),
              ]),
            ),
            SizedBox(width: 12*s),
            SizedBox(width: 178*s, child: _weather(s)),
          ]),
        ),
        SizedBox(height: 6*s),
        Row(children: [
          _sectionTitle('Favorites', s),
          const Spacer(),
          _GlassButton(onPressed: () => _editFavorites(apps), padding: EdgeInsets.symmetric(horizontal: 10*s, vertical: 5*s),
            child: Text('Edit', style: TextStyle(fontSize: 11*s, color: Colors.white70))),
        ]),
        SizedBox(height: 9*s),
        if (favorites.isEmpty)
          _GlassButton(onPressed: () => _editFavorites(apps), child: const Text('Choose your favorite apps'))
        else
          Row(children: [
            for (var i = 0; i < favorites.length; i++) ...[
              if (i != 0) SizedBox(width: 10*s),
              Expanded(child: _AppTile(key: ValueKey(favorites[i].packageName), app: favorites[i], compact: true)),
            ],
            // Preserve approximately eight tile slots when fewer apps are installed.
            for (var i = favorites.length; i < 8; i++) Expanded(child: SizedBox(width: 10*s)),
          ]),
        SizedBox(height: 19*s),
        _sectionTitle('Your entertainment', s),
        SizedBox(height: 9*s),
        Row(children: [
          Expanded(child: _feature('Continue Watching', 'Pick up where you left off', Icons.play_circle_outline, () => _go('Watch'), s)),
          SizedBox(width: 12*s),
          Expanded(child: _feature('Sports Center', 'NFL · NBA · MLB · NHL', Icons.sports_basketball, () => _go('Sports'), s)),
          SizedBox(width: 12*s),
          Expanded(child: _feature('Xbox', 'Your console and HDMI inputs', Icons.sports_esports, () => _go('Gaming'), s)),
        ]),
        SizedBox(height: 14*s),
        Center(child: Text('N I M E R F A M I L Y', style: TextStyle(fontSize: 9*s, color: Colors.white38, letterSpacing: 2*s))),
      ],
    );
  }

  Widget _weather(double s) => Consumer2<WeatherService, SettingsService>(
    builder: (context, service, settings, _) {
      final weather = settings.showWeatherInStatusBar ? service.weatherData : null;
      return _GlassButton(
        onPressed: () async {
          if (!await service.openBreezyWeather() && mounted) _openSettings();
        },
        padding: EdgeInsets.all(15*s),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(weather?.getConditionIcon() ?? Icons.cloud_outlined, size: 27*s, color: const Color(0xFFD4E5F8)),
            SizedBox(width: 8*s),
            Expanded(child: Text(weather?.formatTemperature(useFahrenheit: settings.useFahrenheit) ?? 'Weather',
              style: TextStyle(fontSize: 20*s, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          SizedBox(height: 8*s),
          Text(weather?.location ?? 'Local forecast', style: TextStyle(fontSize: 11*s, color: Colors.white70), maxLines: 1, overflow: TextOverflow.ellipsis),
          SizedBox(height: 4*s),
          Text(weather?.currentCondition ?? 'Configure provider', style: TextStyle(fontSize: 11*s, color: Colors.white54), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );
    },
  );

  Widget _sectionTitle(String text, double s) => Text(text, style: TextStyle(fontSize: 17*s, fontWeight: FontWeight.w600, letterSpacing: -0.3));

  Widget _feature(String title, String subtitle, IconData icon, VoidCallback action, double s) => _GlassButton(
    onPressed: action,
    padding: EdgeInsets.all(13*s),
    child: SizedBox(height: 58*s, child: Row(children: [
      Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 16*s, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
        SizedBox(height: 5*s),
        Text(subtitle, style: TextStyle(fontSize: 11*s, color: Colors.white60), maxLines: 1, overflow: TextOverflow.ellipsis),
      ])),
      SizedBox(width: 7*s),
      Icon(icon, size: 28*s, color: const Color(0xFFC5D7EE)),
    ])),
  );

  Widget _pageHeading(String title, String subtitle, double s) => Padding(
    padding: EdgeInsets.only(top: 16*s, bottom: 18*s),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(fontSize: 33*s, fontWeight: FontWeight.w600, letterSpacing: -1*s)),
      SizedBox(height: 5*s),
      Text(subtitle, style: TextStyle(fontSize: 14*s, color: Colors.white70)),
    ]),
  );

  Widget _sports(double s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _pageHeading('Sports Center', 'Scores, schedules and game status', s),
    Expanded(child: Container(
      padding: EdgeInsets.all(16*s),
      decoration: _glassDecoration(false),
      child: const NimerSportsPanel(embedded: true),
    )),
  ]);

  Widget _gaming(double s) => Consumer<TvInputsService>(builder: (context, service, _) {
    final inputs = service.inputs.where((i) => i.type == TvInputType.hdmi).toList();
    return ListView(children: [
      _pageHeading('Game on.', 'Xbox and your connected devices', s),
      Container(
        padding: EdgeInsets.all(24*s),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22*s),
          gradient: const LinearGradient(colors: [Color(0xFF123C2C), Color(0xFF0A151B)]),
          border: Border.all(color: const Color(0xFF4E8069)),
        ),
        child: Row(children: [
          Icon(Icons.sports_esports, size: 70*s, color: const Color(0xFFA2E3BB)),
          SizedBox(width: 24*s),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Xbox', style: TextStyle(fontSize: 30*s, fontWeight: FontWeight.w600)),
            SizedBox(height: 8*s),
            Text('Choose your console input. The last port is remembered.', style: TextStyle(fontSize: 14*s, color: Colors.white70)),
            SizedBox(height: 14*s),
            _GlassButton(autofocus: true, onPressed: () => showNimerXboxInputs(context), child: const Text('Open Xbox / choose HDMI')),
          ])),
        ]),
      ),
      SizedBox(height: 18*s),
      _sectionTitle('HDMI sources', s),
      SizedBox(height: 10*s),
      if (inputs.isEmpty) const Text('No HDMI inputs detected. Use your TV remote input menu.'),
      Wrap(spacing: 12*s, runSpacing: 10*s, children: [
        for (final input in inputs)
          _GlassButton(onPressed: () async {
            try {
              final ok = await service.switchInput(input.id);
              if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Use your TV remote to switch this input.')));
            } catch (_) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input switching is unavailable.')));
            }
          }, child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.settings_input_hdmi, size: 18*s), SizedBox(width: 8*s), Text(input.label),
          ])),
        _GlassButton(onPressed: _openInputs, child: const Text('All inputs')),
      ]),
    ]);
  });

  Widget _library(List<App> apps, double s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      Expanded(child: _pageHeading('App Library', 'All your installed, visible applications', s)),
      _GlassButton(onPressed: () => _editFavorites(apps), child: const Text('Edit favorites')),
    ]),
    Expanded(child: GridView.builder(
      padding: EdgeInsets.all(8*s),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, crossAxisSpacing: 14*s, mainAxisSpacing: 16*s, childAspectRatio: 1.45),
      itemCount: apps.length,
      itemBuilder: (_, index) => _AppTile(key: ValueKey(apps[index].packageName), app: apps[index], compact: false),
    )),
  ]);

  Widget _watch(double s) {
    final watch = context.watch<WatchNextService>();
    final settings = context.watch<SettingsService>();
    return ListView(children: [
      _pageHeading('Continue Watching', 'Resume content from supported streaming apps', s),
      if (!settings.showContinueWatching)
        _GlassButton(autofocus: true, onPressed: _openSettings, child: const Text('Enable Continue Watching in Settings'))
      else if (!watch.hasPermission)
        _GlassButton(autofocus: true, onPressed: () async { await watch.requestPermission(); await watch.refresh(); }, child: const Text('Grant Watch Next access'))
      else if (watch.programs.isEmpty)
        const Text('No Watch Next items yet. Some streaming apps do not share playback history.')
      else
        const ContinueWatchingRow(isFirstSection: false),
      SizedBox(height: 16*s),
      _GlassButton(onPressed: () => watch.refresh(), child: const Text('Refresh')),
    ]);
  }
}

BoxDecoration _glassDecoration(bool focused, {bool selected = false}) => BoxDecoration(
  color: focused ? const Color(0xFFECF3FC) : selected ? const Color(0x334A6485) : const Color(0x222C405A),
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: focused ? Colors.white : const Color(0x35DCE9FF), width: focused ? 2 : 1),
  boxShadow: focused ? const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 6))] : null,
);

class _GlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onPressed;
  final bool autofocus;
  final bool selected;
  final FocusNode? focusNode;
  final EdgeInsets padding;
  const _GlassButton({required this.child, required this.onPressed, this.autofocus = false, this.selected = false, this.focusNode, this.padding = const EdgeInsets.symmetric(horizontal: 15, vertical: 10)});
  @override
  State<_GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<_GlassButton> {
  bool _focused = false;
  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    focusNode: widget.focusNode,
    autofocus: widget.autofocus,
    actions: <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) { widget.onPressed(); return null; }),
      ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) { widget.onPressed(); return null; }),
    },
    onFocusChange: (value) {
      setState(() => _focused = value);
      if (value && Scrollable.maybeOf(context) != null) {
        Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 160), alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      }
    },
    child: GestureDetector(
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _focused ? 1.025 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: widget.padding,
          decoration: _glassDecoration(_focused, selected: widget.selected),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: _focused ? const Color(0xFF101B2A) : Colors.white),
            child: IconTheme.merge(data: IconThemeData(color: _focused ? const Color(0xFF101B2A) : Colors.white), child: widget.child),
          ),
        ),
      ),
    ),
  );
}

class _AppTile extends StatefulWidget {
  final App app;
  final bool compact;
  const _AppTile({super.key, required this.app, required this.compact});
  @override
  State<_AppTile> createState() => _AppTileState();
}

class _AppTileState extends State<_AppTile> {
  bool _focused = false;
  late Future<Uint8List> _art;

  @override
  void initState() {
    super.initState();
    _art = _load();
  }

  Future<Uint8List> _load() async {
    final service = context.read<AppsService>();
    final banner = await service.getAppBanner(widget.app.packageName);
    if (banner.isNotEmpty) return banner;
    return service.getAppIcon(widget.app.packageName);
  }

  void _launch() => context.read<AppsService>().launchApp(widget.app);

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    actions: <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) { _launch(); return null; }),
      ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) { _launch(); return null; }),
    },
    onFocusChange: (focused) {
      setState(() => _focused = focused);
      if (focused && Scrollable.maybeOf(context) != null) Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 160));
    },
    child: GestureDetector(
      onTap: _launch,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedScale(
          scale: _focused ? 1.07 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: const Color(0xFF1A283B),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: _focused ? Colors.white : const Color(0x30FFFFFF), width: 2),
                boxShadow: _focused ? const [BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 6))] : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: FutureBuilder<Uint8List>(
                  future: _art,
                  builder: (_, snap) {
                    if (snap.hasData && snap.data!.isNotEmpty) {
                      return Image.memory(snap.data!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _fallback());
                    }
                    return _fallback();
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(!widget.compact || _focused ? widget.app.name : ' ',
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: _focused ? Colors.white : Colors.white70)),
      ]),
    ),
  );

  Widget _fallback() => Center(child: Padding(padding: const EdgeInsets.all(6), child: Text(widget.app.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis)));
}

class _MidnightBackground extends StatelessWidget {
  const _MidnightBackground();
  @override
  Widget build(BuildContext context) => Consumer<WallpaperService>(
    builder: (context, wallpaper, _) {
      final image = wallpaper.wallpaper;
      final useLandscape = wallpaper.gradient.name == 'NimerFamily Midnight';
      return Stack(fit: StackFit.expand, children: [
        if (image != null)
          Image(image: image, key: ValueKey(wallpaper.version), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const CustomPaint(painter: _MountainPainter()))
        else if (useLandscape)
          const CustomPaint(painter: _MountainPainter())
        else
          DecoratedBox(decoration: BoxDecoration(gradient: wallpaper.gradient.gradient)),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0x33030712), Color(0x15030712), Color(0xDD060B14), Color(0xFF060B14)],
          stops: [0, 0.28, 0.69, 1],
        ))),
      ]);
    },
  );
}

/// A resolution-independent original scenic wallpaper. Painted only on resize.
class _MountainPainter extends CustomPainter {
  const _MountainPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFF081425), Color(0xFF3C536B), Color(0xFFB59A91)],
      stops: [0.05, 0.55, 1],
    ).createShader(rect));
    final glow = Rect.fromCircle(center: Offset(size.width * .78, size.height * .24), radius: size.width * .34);
    canvas.drawOval(glow, Paint()..shader = const RadialGradient(colors: [Color(0x80E9C6A6), Color(0x00E9C6A6)]).createShader(glow));
    void ridge(List<double> values, Color color) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i < values.length; i++) {
        path.lineTo(size.width * i / (values.length - 1), size.height * values[i]);
      }
      path.lineTo(size.width, size.height); path.close();
      canvas.drawPath(path, Paint()..color = color);
    }
    ridge([.52,.37,.43,.21,.36,.30,.48,.38,.44,.24,.40,.36,.48], const Color(0xFF53647B));
    ridge([.58,.47,.50,.33,.51,.44,.56,.49,.40,.54,.36,.50,.55], const Color(0xFF293E55));
    ridge([.66,.58,.63,.53,.59,.62,.55,.62,.52,.64,.57,.62,.68], const Color(0xFF172A3E));
    final water = Rect.fromLTWH(0, size.height*.66, size.width, size.height*.34);
    canvas.drawRect(water, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF263C50), Color(0xFF080F1D)]).createShader(water));
    final random = math.Random(14);
    final paint = Paint()..color = const Color(0x20C3D1DD)..strokeWidth = 0.6;
    for (var i = 0; i < 70; i++) {
      final y = size.height * (.66 + random.nextDouble()*.19);
      final x = random.nextDouble()*size.width;
      canvas.drawLine(Offset(x,y), Offset(math.min(size.width,x+12+random.nextDouble()*70),y),paint);
    }
  }
  @override
  bool shouldRepaint(covariant _MountainPainter oldDelegate) => false;
}
