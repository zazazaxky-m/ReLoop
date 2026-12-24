import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../shared/widgets/adaptive_layout.dart';
import '../../shared/widgets/reloop_button.dart';
import '../../shared/widgets/reloop_logo.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import 'onboarding_art.dart';

const _pages = [
  (
    title: 'Botol bekasmu ada nilainya',
    description: 'Setor botol dan kaleng bekas di mesin ReLoop, saldonya masuk ke dompetmu.',
  ),
  (
    title: 'Scan, lalu masukkan',
    description: 'Pindai QR di layar mesin terdekat, lalu masukkan sampahmu ke lubangnya.',
  ),
  (
    title: 'Cairkan ke e-wallet',
    description: 'Kumpulkan saldo dari setiap setoran, lalu kirim ke e-wallet atau rekening bankmu.',
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  final _storage = const FlutterSecureStorage();
  int _page = 0;

  bool get _isLastPage => _page == _pages.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Load the later pages' images now, so they are there on the first swipe.
    for (final image in OnboardingArt.images) {
      precacheImage(AssetImage(image), context);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    await _storage.write(key: 'onboarding_completed', value: 'true');
    if (mounted) context.go('/login');
  }

  void _goTo(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.isDarkMode ? ReLoopColors.backgroundDark : ReLoopColors.paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(ReLoopSpacing.xxl, ReLoopSpacing.sm, ReLoopSpacing.md, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const ReLoopLogo(height: 32),
                  Visibility(
                    visible: !_isLastPage,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: TextButton(
                      onPressed: _isLastPage ? null : () => _goTo(_pages.length - 1),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(72, ReLoopA11y.minTouchTarget),
                        foregroundColor: context.reloopForeground,
                      ),
                      child: const Text('Lewati'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: LayoutBuilder(builder: _buildPages)),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ReLoopSpacing.xxl,
                ReLoopSpacing.lg,
                ReLoopSpacing.xxl,
                ReLoopSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    label: 'Halaman ${_page + 1} dari ${_pages.length}',
                    excludeSemantics: true,
                    child: SmoothPageIndicator(
                      controller: _controller,
                      count: _pages.length,
                      effect: ExpandingDotsEffect(
                        activeDotColor: context.reloopBrandText,
                        dotColor: context.reloopForeground.withValues(alpha: .2),
                        dotHeight: 6,
                        dotWidth: 6,
                        expansionFactor: 4,
                      ),
                    ),
                  ),
                  const SizedBox(height: ReLoopSpacing.xl),
                  PageControl(child: ReLoopButton(
                    label: _isLastPage ? 'Mulai' : 'Lanjut',
                    size: ReLoopButtonSize.lg,
                    onPressed: _isLastPage ? _complete : () => _goTo(_page + 1),
                  )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The artwork stays in place behind the pages, which only hold the text. It
  /// gets the height that the longest text leaves.
  Widget _buildPages(BuildContext context, BoxConstraints constraints) {
    final titleStyle = Theme.of(context).textTheme.headlineLarge!.copyWith(
          fontSize: 32,
          height: 1.08,
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
          color: context.isDarkMode ? ReLoopColors.foregroundDark : ReLoopColors.ink,
        );
    final descriptionStyle = Theme.of(context).textTheme.bodyLarge!.copyWith(
          fontSize: 16,
          height: 1.45,
          // The usual muted grey is too light on the cream paper.
          color: context.isDarkMode
              ? ReLoopColors.mutedDark
              : ReLoopColors.foreground.withValues(alpha: .78),
        );
    final height = constraints.maxHeight;
    final textHeight = _longestText(
      context,
      constraints.maxWidth - 2 * ReLoopSpacing.xxl,
      titleStyle,
      descriptionStyle,
    );
    final artHeight = math.max(height - textHeight, height * .35);

    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: artHeight,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final page = _controller.hasClients && _controller.position.haveDimensions
                  ? _controller.page!
                  : _page.toDouble();
              return OnboardingArt(
                page: MediaQuery.disableAnimationsOf(context) ? page.roundToDouble() : page,
              );
            },
          ),
        ),
        PageView(
          controller: _controller,
          onPageChanged: (page) => setState(() => _page = page),
          children: [
            for (final page in _pages)
              Padding(
                padding: EdgeInsets.only(top: artHeight),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: ReLoopSpacing.xxl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: ReLoopSpacing.lg),
                      Semantics(header: true, child: Text(page.title, style: titleStyle)),
                      const SizedBox(height: ReLoopSpacing.md),
                      Text(page.description, style: descriptionStyle),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  double _longestText(BuildContext context, double width, TextStyle title, TextStyle description) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    double heightOf(String text, TextStyle style) {
      painter
        ..text = TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style))
        ..layout(maxWidth: width);
      return painter.height;
    }

    var longest = 0.0;
    for (final page in _pages) {
      longest = math.max(
        longest,
        heightOf(page.title, title) + heightOf(page.description, description),
      );
    }
    painter.dispose();
    return (longest + ReLoopSpacing.lg + ReLoopSpacing.md).ceilToDouble();
  }
}
