import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import '../../theme/icons.dart';
import 'adaptive_layout.dart';

class PromoCarousel extends StatefulWidget {
  const PromoCarousel({super.key});

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  /// Keeps the banner from taking over a tablet screen.
  static const double _maxHeight = 180;

  /// Wider than this, the frame cuts off the heads of the people in the photo.
  static const double _photoRatio = 2.4;

  final PageController _controller = PageController();
  List<_PromoSlide> _slides = const [];
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final response = await context.read<ApiClient>().get(
        '/api/public/hero-slides',
      );
      final data = response.data as Map<String, dynamic>;
      final slides = (data['slides'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_PromoSlide.fromJson)
          .where((slide) => slide.imageUrl.isNotEmpty)
          .toList();
      if (!mounted || slides.isEmpty) return;
      setState(() => _slides = slides);
      _startTimer();
    } catch (_) {
      // Konten utama tetap dapat dipakai ketika banner belum tersedia.
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_slides.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_controller.hasClients) return;
      _controller.animateToPage(
        (_index + 1) % _slides.length,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _open(_PromoSlide slide) async {
    final href = slide.href.trim();
    if (href.isEmpty) return;
    if (href.startsWith('http://') || href.startsWith('https://')) {
      // Not canLaunchUrl: Android 11+ hides other apps from it, so it says no
      // although a browser is there.
      var opened = false;
      try {
        opened = await launchUrl(Uri.parse(href), mode: LaunchMode.externalApplication);
      } on Exception catch (error) {
        debugPrint('Promo link did not open: $error');
      }
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tautan tidak bisa dibuka.')),
        );
      }
      return;
    }
    if (mounted) context.push(href);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = math.min(_maxHeight, screen.height / 3);

        // From edge to edge on phones, also past the padding of the page.
        if (!hasSideNavigation(screen) && screen.width / _photoRatio <= maxHeight) {
          return SizedBox(
            height: screen.width / _photoRatio,
            child: OverflowBox(
              minWidth: screen.width,
              maxWidth: screen.width,
              child: _slider(photoWidth: screen.width, withText: false),
            ),
          );
        }

        // On a wide screen the photo keeps its shape and the text of the slide
        // stands beside it. Stretching the photo would leave a strip of it.
        final width = constraints.maxWidth;
        final beside = width / _photoRatio > maxHeight;
        final photoWidth = beside ? math.min(maxHeight * 2, width * .55) : width;
        return Container(
          height: beside ? maxHeight : width / _photoRatio,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: context.reloopBrandSoft,
            borderRadius: ReLoopRadius.brLg,
          ),
          child: _slider(photoWidth: photoWidth, withText: beside),
        );
      },
    );
  }

  Widget _slider({required double photoWidth, required bool withText}) {
    if (_slides.isEmpty) return const _PromoPlaceholder();
    return Stack(
      children: [
        Positioned.fill(
          child: PageView.builder(
            controller: _controller,
            itemCount: _slides.length,
            onPageChanged: (value) => setState(() => _index = value),
            itemBuilder: (context, index) => _slide(_slides[index], photoWidth, withText),
          ),
        ),
        if (_slides.length > 1)
          Positioned(
            left: 0,
            width: photoWidth - 14,
            bottom: 9,
            child: Align(alignment: Alignment.centerRight, child: _dots()),
          ),
      ],
    );
  }

  Widget _slide(_PromoSlide slide, double photoWidth, bool withText) {
    final photo = CachedNetworkImage(
      imageUrl: slide.imageUrl,
      width: photoWidth,
      height: double.infinity,
      fit: BoxFit.cover,
      placeholder: (_, _) => ColoredBox(color: context.reloopBrandSoftStrong),
      errorWidget: (_, _, _) => const _PromoPlaceholder(), // coverage:ignore-line
    );
    return Semantics(
      button: slide.href.isNotEmpty,
      label: withText && slide.description.isNotEmpty
          ? '${slide.title} ${slide.description}'
          : slide.title,
      child: InkWell(
        onTap: slide.href.isEmpty ? null : () => _open(slide),
        child: withText
            ? Row(
                children: [
                  photo,
                  Expanded(child: ExcludeSemantics(child: _SlideText(slide))),
                ],
              )
            : photo,
      ),
    );
  }

  Widget _dots() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .28),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _slides.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: i == _index ? 12 : 5,
              height: 5,
              decoration: BoxDecoration(
                color: i == _index ? Colors.white : Colors.white54,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
        ],
      ),
    );
  }
}

class _SlideText extends StatelessWidget {
  const _SlideText(this.slide);

  final _PromoSlide slide;

  @override
  Widget build(BuildContext context) {
    // The banner has a fixed height, so its text grows only a little.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: ReLoopSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              slide.title,
              maxLines: constraints.maxHeight < 150 ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              textScaler: scaler,
              style: TextStyle(
                fontSize: 17,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: context.reloopForeground,
              ),
            ),
            if (slide.description.isNotEmpty) ...[
              const SizedBox(height: ReLoopSpacing.xs),
              Text(
                slide.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: scaler,
                style: TextStyle(fontSize: 13, height: 1.35, color: context.reloopMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PromoPlaceholder extends StatelessWidget {
  const _PromoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF176333), Color(0xFF249A4D)],
        ),
      ),
      child: Center(
        child: Icon(ReLoopIcons.machine, color: Colors.white54, size: 52),
      ),
    );
  }
}

class _PromoSlide {
  const _PromoSlide({
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.href,
  });

  final String title;
  final String description;
  final String imageUrl;
  final String href;

  factory _PromoSlide.fromJson(Map<String, dynamic> json) {
    final rawImageUrl = json['imageUrl']?.toString().trim() ?? '';
    return _PromoSlide(
      title: json['title']?.toString() ?? 'Program ReLoop',
      description: json['description']?.toString().trim() ?? '',
      imageUrl: _resolveImageUrl(rawImageUrl),
      href: json['href']?.toString() ?? '',
    );
  }
}

String _resolveImageUrl(String value) {
  if (value.isEmpty ||
      value.startsWith('http://') ||
      value.startsWith('https://')) {
    return value;
  }

  final base = ApiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
  final path = value.startsWith('/') ? value : '/$value';
  return '$base$path';
}
