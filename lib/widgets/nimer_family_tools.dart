// NimerFamily additions, distributed under GPL-3.0-or-later.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flauncher/providers/tv_inputs_service.dart';
import 'package:flauncher/models/tv_input.dart';

/// Remembers the user's Xbox port; never assumes the port number.
Future<void> showNimerXboxInputs(BuildContext context) async {
  final service = context.read<TvInputsService>();
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  final saved = prefs.getString('nimer_xbox_input');
  final inputs = service.inputs.where((i) => i.type == TvInputType.hdmi).toList();
  inputs.sort((a, b) => (a.id == saved ? 0 : 1).compareTo(b.id == saved ? 0 : 1));
  final chosen = await showDialog<TvInput>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Xbox · HDMI'),
      content: SizedBox(
        width: 380,
        height: 240,
        child: inputs.isEmpty
            ? const Center(child: Text('No HDMI inputs detected. Use the TV remote input menu.'))
            : ListView.builder(
                itemCount: inputs.length,
                itemBuilder: (_, index) {
                  final input = inputs[index];
                  return TextButton.icon(
                    autofocus: index == 0,
                    icon: Icon(input.id == saved ? Icons.sports_esports : Icons.settings_input_hdmi),
                    label: Text(input.id == saved ? input.label + ' · Xbox' : input.label),
                    onPressed: () => Navigator.of(ctx).pop(input),
                  );
                },
              ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel'))],
    ),
  );
  if (chosen == null || !context.mounted) return;
  try {
    final ok = await service.switchInput(chosen.id);
    if (ok) {
      await prefs.setString('nimer_xbox_input', chosen.id);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input could not be switched. Use the TV remote input menu.')));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Input switching is unavailable on this device.')));
    }
  }
}

class NimerScore {
  final String matchup;
  final String status;
  const NimerScore(this.matchup, this.status);

  static List<NimerScore> parse(String raw) {
    final root = jsonDecode(raw);
    if (root is! Map || root['events'] is! List) {
      throw const FormatException('Invalid scoreboard');
    }
    final rows = <NimerScore>[];
    for (final event in root['events'] as List) {
      if (event is! Map) continue;
      final competitions = event['competitions'];
      if (competitions is! List || competitions.isEmpty) continue;
      final game = competitions.first;
      if (game is! Map || game['competitors'] is! List) continue;
      final teams = <String>[];
      for (final entry in game['competitors'] as List) {
        if (entry is! Map || entry['team'] is! Map) continue;
        final team = entry['team'] as Map;
        final name = team['abbreviation'] ?? team['shortDisplayName'] ?? 'Team';
        final score = entry['score'];
        teams.add(score == null ? '$name' : '$name  $score');
      }
      if (teams.length < 2) continue;
      final status = game['status'];
      final type = status is Map ? status['type'] : null;
      final detail = type is Map ? type['shortDetail'] ?? type['detail'] : null;
      rows.add(NimerScore(teams.join('  ·  '), detail?.toString() ?? 'Status unavailable'));
    }
    return rows;
  }
}

class NimerSportsPanel extends StatefulWidget {
  final bool embedded;
  const NimerSportsPanel({super.key, this.embedded = false});

  @override
  State<NimerSportsPanel> createState() => _NimerSportsPanelState();
}

class _NimerSportsPanelState extends State<NimerSportsPanel> {
  static const leagues = <String, String>{
    'NFL': 'football/nfl',
    'NBA': 'basketball/nba',
    'MLB': 'baseball/mlb',
    'NHL': 'hockey/nhl',
  };
  String _league = 'NFL';
  List<NimerScore>? _scores;
  DateTime? _updated;
  bool _busy = false;
  bool _failed = false;
  int _request = 0;
  HttpClient? _client;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed && !_busy) {
        _load();
      }
    });
  }

  Future<void> _load() async {
    final request = ++_request;
    _client?.close(force: true);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    _client = client;
    setState(() { _busy = true; _failed = false; });
    try {
      final uri = Uri.https('site.api.espn.com', '/apis/site/v2/sports/' + leagues[_league]! + '/scoreboard');
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 10));
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await req.close().timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) throw HttpException('Score service unavailable');
      final raw = await utf8.decoder.bind(response).join().timeout(const Duration(seconds: 10));
      final scores = NimerScore.parse(raw);
      if (mounted && request == _request) {
        setState(() { _scores = scores; _updated = DateTime.now(); _busy = false; });
      }
    } catch (_) {
      if (mounted && request == _request) {
        setState(() { _busy = false; _failed = true; });
      }
    } finally {
      client.close(force: true);
    }
  }

  void _select(String league) {
    if (league == _league) return;
    setState(() { _league = league; _scores = null; _updated = null; });
    _load();
  }

  @override
  void dispose() {
    _request++;
    _timer?.cancel();
    _client?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final updated = _updated;
    final scores = _scores;
    final dialog = AlertDialog(
      title: const Text('NimerFamily · Sports'),
      content: SizedBox(
        width: 560,
        height: 300,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              children: leagues.keys.map((league) => ChoiceChip(
                label: Text(league),
                selected: league == _league,
                autofocus: league == _league,
                onSelected: (_) => _select(league),
              )).toList(),
            ),
            const SizedBox(height: 10),
            Text(
              _failed ? 'Scores unavailable. Try Refresh.' :
              updated == null ? 'Loading scoreboard…' :
              'ESPN · Updated ' + MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(updated)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_failed && updated != null)
              const Text('Showing last successful update', style: TextStyle(color: Colors.amber)),
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 6),
            Expanded(
              child: scores == null
                  ? const SizedBox.shrink()
                  : scores.isEmpty
                      ? const Center(child: Text('No games listed for this league.'))
                      : ListView.builder(
                          itemCount: scores.length,
                          itemBuilder: (_, index) {
                            final score = scores[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.07),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ListTile(
                                  title: Text(score.matchup, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text(score.status),
                                  dense: true,
                                ),
                              ),
                            );
                          },
                        ),
            ),
            const Text('Unofficial scoreboard feed; may be delayed.', style: TextStyle(fontSize: 11, color: Colors.white54)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : _load, child: const Text('Refresh')),
        if (!widget.embedded) TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
      ],
    );
    if (!widget.embedded) return dialog;
    return Column(children: [Expanded(child: dialog.content!), Row(mainAxisAlignment: MainAxisAlignment.end, children: dialog.actions!)]);
  }
}
