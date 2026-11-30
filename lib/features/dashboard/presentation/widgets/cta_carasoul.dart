import 'package:exim_lab/features/dashboard/data/models/dashboard_response.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:exim_lab/features/dashboard/presentation/widgets/dots_iniidcator.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:provider/provider.dart';
import 'package:exim_lab/core/services/analytics_service.dart';
import 'package:exim_lab/core/services/internal_link_router.dart';

class CtaCarousel extends StatefulWidget {
  final List<BannerModel> banners;
  const CtaCarousel({super.key, required this.banners});

  @override
  State<CtaCarousel> createState() => CtaCarouselState();
}

class CtaCarouselState extends State<CtaCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.92);
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.banners.isNotEmpty) {
      _startAutoScroll();
    }
  }

  void _startAutoScroll() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 4));
      if (!mounted) return;
      if (widget.banners.isEmpty) return;

      _currentIndex = (_currentIndex + 1) % widget.banners.length;
      if (_controller.hasClients) {
        _controller.animateToPage(
          _currentIndex,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox();

    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 16 / 8,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.banners.length,
            onPageChanged: (index) {
              setState(() => _currentIndex = index);
            },
            itemBuilder: (context, index) {
              final banner = widget.banners[index];

              return Padding(
                padding: EdgeInsets.symmetric(horizontal: 1.5.w, vertical: 1.h),
                child: GestureDetector(
                  onTap: () {
                    context.read<AnalyticsService>().logBannerClick(
                      ctaUrl: banner.ctaUrl,
                      imageUrl: banner.imageUrl,
                    );
                    if (banner.ctaUrl.isEmpty) return;
                    // Internal page (e.g. premium://premium-features) —
                    // falls back to launching externally for a plain URL.
                    if (!InternalLinkRouter.tryOpen(context, banner.ctaUrl)) {
                      launchUrlString(banner.ctaUrl);
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: cs.shadow.withValues(alpha: 0.12),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                        BoxShadow(
                          color: cs.primary.withValues(alpha: 0.06),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        width: double.infinity,
                        height: double.infinity,
                        // Solid backdrop shows behind the letterboxed edges
                        // once the image is fit fully inside (no cropping).
                        color: const Color(0xFF030E30),
                        child: CachedNetworkImage(
                          imageUrl: banner.imageUrl,
                          memCacheWidth:
                              (100.w * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: double.infinity,
                          placeholder: (context, url) => Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  cs.primary.withValues(alpha: 0.1),
                                  cs.secondary.withValues(alpha: 0.1),
                                ],
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                Icons.image_rounded,
                                size: 40,
                                color: cs.primary.withValues(alpha: 0.3),
                              ),
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  cs.primary.withValues(alpha: 0.15),
                                  cs.secondary.withValues(alpha: 0.15),
                                ],
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                Icons.broken_image_rounded,
                                size: 40,
                                color: cs.primary.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(height: 1.h),
        DotsIndicator(
          count: widget.banners.length,
          currentIndex: _currentIndex,
        ),
      ],
    );
  }
}
