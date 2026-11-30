import 'package:exim_lab/common/widgets/word_safe_text.dart';
import 'package:exim_lab/localization/app_localization.dart';
import 'package:flutter/material.dart';

const _gold = Color(0xFFFFD000);

class ExploreItem {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool isLocked;

  const ExploreItem({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    this.isLocked = false,
  });
}

/// All tools and shortcuts in one grid. "See More" reveals the rest in place.
class ExploreSection extends StatefulWidget {
  static const collapsedCount = 6;

  final List<ExploreItem> items;

  const ExploreSection({super.key, required this.items});

  @override
  State<ExploreSection> createState() => _ExploreSectionState();
}

class _ExploreSectionState extends State<ExploreSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final items = _expanded
        ? widget.items
        : widget.items.take(ExploreSection.collapsedCount).toList();
    final hasMore = widget.items.length > ExploreSection.collapsedCount;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.translate('explore_title'),
                  style: const TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              if (hasMore)
                TextButton.icon(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  iconAlignment: IconAlignment.end,
                  icon: Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: _gold,
                    size: 20,
                  ),
                  label: Text(
                    t.translate(_expanded ? 'see_less' : 'see_more'),
                    style: const TextStyle(
                      color: _gold,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            alignment: Alignment.topCenter,
            child: GridView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 116,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) => _Tile(items[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final ExploreItem item;
  const _Tile(this.item);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              item.color.withValues(alpha: 0.38),
              const Color(0xFF061544),
            ],
          ),
          border: Border.all(color: item.color.withValues(alpha: 0.55)),
        ),
        child: InkWell(
          onTap: item.onTap,
          borderRadius: radius,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 12, 6, 8),
                child: Column(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: item.color,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(item.icon, color: Colors.white, size: 26),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Center(
                        child: WordSafeText(
                          item.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (item.isLocked)
                const Positioned(
                  top: 7,
                  right: 7,
                  child: Icon(Icons.lock_rounded, color: _gold, size: 15),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
