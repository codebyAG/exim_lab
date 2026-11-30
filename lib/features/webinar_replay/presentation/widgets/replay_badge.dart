import 'dart:async';

import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/features/webinar_replay/data/models/replay_models.dart';
import 'package:exim_lab/features/webinar_replay/data/services/replay_service.dart';
import 'package:exim_lab/features/webinar_replay/presentation/screens/replay_player_screen.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Floating "WEBINAR REPLAY" pill on the home screen. Renders nothing when
/// there is no replay.
class ReplayBadge extends StatefulWidget {
  const ReplayBadge({super.key});

  @override
  State<ReplayBadge> createState() => _ReplayBadgeState();
}

class _ReplayBadgeState extends State<ReplayBadge> with WidgetsBindingObserver {
  ReplayData? _data;
  Timer? _endTimer;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetch();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _fetch();
    if (state == AppLifecycleState.paused) _endTimer?.cancel();
  }

  @override
  void dispose() {
    _endTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _fetch() async {
    if (_fetching) return;
    _fetching = true;
    final data = await ReplayService().current();
    _fetching = false;
    if (mounted) _show(data);
  }

  /// Shows [data] and hides it again once `endsAt` passes.
  void _show(ReplayData? data) {
    _endTimer?.cancel();
    final now = DateTime.now();
    final ended = data?.webinar.hasEnded(now) ?? true;
    final endsAt = data?.webinar.endsAt;
    if (!ended && endsAt != null) {
      _endTimer = Timer(endsAt.difference(now), () {
        if (mounted) setState(() => _data = null);
      });
    }
    setState(() => _data = ended ? null : data);
  }

  Future<void> _open(ReplayData data) async {
    context.read<AnalyticsService>().logEvent('webinar_badge_tap');
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ReplayPlayerScreen(data: data)));
    // Back on home: the replay may have been switched off meanwhile.
    if (mounted) _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    final label = AppLocalizations.of(context).translate('webinar_badge');
    final extra = data.webinar.safeBadgeText;

    return Material(
      color: const Color(0xFFC8151B),
      elevation: 6,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () => _open(data),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.play_circle_fill_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              if (extra.isNotEmpty) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    extra,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
