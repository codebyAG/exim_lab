import 'package:exim_lab/features/webinar_replay/data/models/replay_models.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';

class ReplayChatPanel extends StatefulWidget {
  /// Oldest first.
  final List<ReplayComment> comments;
  final bool canComment;
  final bool showLoginHint;

  /// Returns true when the text was accepted.
  final Future<bool> Function(String text) onSend;

  const ReplayChatPanel({
    super.key,
    required this.comments,
    required this.canComment,
    required this.showLoginHint,
    required this.onSend,
  });

  @override
  State<ReplayChatPanel> createState() => _ReplayChatPanelState();
}

class _ReplayChatPanelState extends State<ReplayChatPanel> {
  static const _maxLength = 500;

  final _input = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final accepted = await widget.onSend(text);
    if (!mounted) return;
    if (accepted) _input.clear();
    setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final comments = widget.comments;

    return Column(
      children: [
        Expanded(
          // Reversed so the newest comment stays in view without scrolling.
          child: comments.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      t.translate('webinar_no_comments'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white54),
                    ),
                  ),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: comments.length,
                  itemBuilder: (_, i) =>
                      _tile(comments[comments.length - 1 - i]),
                ),
        ),
        if (widget.canComment)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    maxLength: _maxLength,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: t.translate('webinar_comment_hint'),
                      hintStyle: const TextStyle(color: Colors.white54),
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white10,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded, color: Colors.white),
                ),
              ],
            ),
          )
        else if (widget.showLoginHint)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              t.translate('webinar_login_to_comment'),
              style: const TextStyle(color: Colors.white54),
            ),
          ),
      ],
    );
  }

  Widget _tile(ReplayComment c) {
    final t = AppLocalizations.of(context);
    final tag = t.translate(
      c.fromOriginalSession ? 'webinar_tag_session' : 'webinar_tag_viewer',
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  c.authorName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFFD000),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                c.pending ? '$tag · ${t.translate('webinar_pending')}' : tag,
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
            ],
          ),
          Text(
            c.text,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
