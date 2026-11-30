import 'package:exim_lab/common/widgets/auto_scroller.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:exim_lab/core/constants/gallery_constants.dart';
import 'package:exim_lab/features/app_content/data/models/app_content_models.dart';
import 'package:exim_lab/features/app_content/presentation/providers/app_content_provider.dart';
import 'package:exim_lab/features/app_content/presentation/widgets/cached_video_view.dart';
import 'package:provider/provider.dart';
import 'package:exim_lab/features/gallery/presentation/screens/gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

class GalleryMarquee extends StatefulWidget {
  const GalleryMarquee({super.key});

  @override
  State<GalleryMarquee> createState() => _GalleryMarqueeState();
}

class _GalleryMarqueeState extends State<GalleryMarquee> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Manifest-driven success stories (cached locally). Falls back to the
    // bundled list until the backend has any uploaded.
    final stories = context
        .watch<AppContentProvider>()
        .successStories
        .where((i) => i.isImage)
        .toList();
    final urls = GalleryConstants.galleryUrls;
    final count = stories.isNotEmpty ? stories.length : urls.length;
    if (count == 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.5.h),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Success Stories",
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  fontFamily: 'Plus Jakarta Sans',
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const GalleryScreen()),
                  );
                },
                child: Text(
                  "See All →",
                  style: TextStyle(
                    color: const Color(0xFFFFD000),
                    fontWeight: FontWeight.bold,
                    fontSize: 12.sp,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 18.h,
          child: AutoScroller(
            controller: _scrollController,
            pixelsPerSecond: 33,
            child: ListView.builder(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              // Infinite loop using modulo
              itemBuilder: (context, index) {
                final i = index % count;
                return _buildGalleryCard(
                  context,
                  stories.isNotEmpty ? null : urls[i],
                  stories.isNotEmpty ? stories[i] : null,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  // Decode near the card's size, not the camera original. A little wider than
  // the card because `cover` crops landscape photos.
  int _decodeWidth(BuildContext context) =>
      (55.w * MediaQuery.devicePixelRatioOf(context)).round();

  Widget _buildGalleryCard(BuildContext context, String? url, MediaItem? item) {
    return Container(
      width: 40.w,
      margin: EdgeInsets.only(right: 3.w, bottom: 1.h),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: item != null
            ? CachedMediaImage(item: item, cacheWidth: _decodeWidth(context))
            : CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                memCacheWidth: _decodeWidth(context),
                placeholder: (context, url) => Container(
                  color: Colors.white.withValues(alpha: 0.05),
                  child: const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                errorWidget: (context, url, error) => const Icon(Icons.error),
              ),
      ),
    );
  }
}
