import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../shared/widgets/payout_provider_icon.dart';
import '../../shared/widgets/reloop_logo.dart';
import '../../theme/colors.dart';
import '../../theme/dimens.dart';
import 'onboarding_ribbon.dart';

/// The artwork behind the onboarding text. One bottle travels through the
/// three pages: it lies in the ribbon, goes into the machine, and comes back
/// as a receipt. Everything follows [page], so it moves with the finger.
///
/// The images are smaller copies of the landing page's artwork in
/// `public/landing`; the phone next to the machine shows rupiah here.
class OnboardingArt extends StatefulWidget {
  const OnboardingArt({super.key, required this.page});

  /// Position of the page view: 0 is the first page, 1.5 is halfway between
  /// the second and the third.
  final double page;

  static const images = [
    'assets/images/onboarding/bottle.webp',
    'assets/images/onboarding/can.webp',
    'assets/images/onboarding/machine.webp',
  ];

  static const bottleKey = ValueKey('onboarding-bottle');
  static const machineKey = ValueKey('onboarding-machine');

  @override
  State<OnboardingArt> createState() => _OnboardingArtState();
}

class _OnboardingArtState extends State<OnboardingArt> with SingleTickerProviderStateMixin {
  /// Where the light on the ribbon is, as fast as on the landing page.
  late final _light = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _runLight();
  }

  @override
  void didUpdateWidget(OnboardingArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    _runLight();
  }

  /// The ribbon only shows until the second page is reached.
  void _runLight() {
    final run = widget.page < 1 && !_reduceMotion;
    if (run && !_light.isAnimating) _light.repeat();
    if (!run && _light.isAnimating) _light.stop();
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  // All positions are in a scene of this size, scaled to the space there is.
  static const _scene = Size(393, 430);

  static const _bottleStart = Offset(200, 206);
  static const _bottleHeight = 384.0;
  static const _bottleRatio = 708 / 1000;

  static const _machineSize = Size(368, 395);
  static const _machineCenter = Offset(200, 216);
  // Centre of the round opening, from the middle of machine.webp.
  static const _opening = Offset(-.319 * 368, -.095 * 395);
  static const _bottleHeightInOpening = 52.0;

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final unit = math.min(size.width / _scene.width, size.height / _scene.height);
          final origin = Offset(
            (size.width - _scene.width * unit) / 2,
            (size.height - _scene.height * unit) / 2,
          );
          // How far a piece moves to be off the screen, in scene units.
          final away = size.width / unit;

          Widget piece(Offset center, Size box, Widget child, {double turn = 0, Key? key}) {
            final at = origin + center * unit;
            final width = box.width * unit, height = box.height * unit;
            return Positioned(
              key: key,
              left: at.dx - width / 2,
              top: at.dy - height / 2,
              width: width,
              height: height,
              child: turn == 0 ? child : Transform.rotate(angle: turn, child: child),
            );
          }

          final toMachine = page.clamp(0.0, 1.0);
          final toReceipt = (page - 1).clamp(0.0, 1.0);

          final machine = _machineCenter + Offset(away * (1 - toMachine) - away * toReceipt, 0);
          // The bottle keeps its size at first and dives in at the end.
          final dive = Curves.easeIn.transform(toMachine);
          final bottle = Offset.lerp(_bottleStart, machine + _opening, dive)!;
          final bottleHeight =
              _bottleHeight * math.pow(_bottleHeightInOpening / _bottleHeight, dive);

          // The ribbon's plate has a bottle of 675 high at (650, 396).
          const ribbonScale = _bottleHeight / 675;
          final ribbonSize = RibbonShape.plate * ribbonScale;
          final ribbon = _bottleStart +
              ribbonSize.center(Offset.zero) -
              const Offset(650, 396) * ribbonScale -
              Offset(away * 1.4 * toMachine, 0);

          final receiptIn = Curves.easeOut.transform(toReceipt);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (toMachine < 1) piece(ribbon, ribbonSize, _ribbon(inFront: false)),
              if (toMachine > 0 && toReceipt < 1)
                piece(machine, _machineSize, _image(OnboardingArt.images[2]), key: OnboardingArt.machineKey),
              if (toReceipt < 1)
                piece(
                  bottle,
                  Size(bottleHeight * _bottleRatio, bottleHeight),
                  _image(OnboardingArt.images[0]),
                  key: OnboardingArt.bottleKey,
                ),
              if (toMachine < 1) ...[
                piece(ribbon, ribbonSize, _ribbon(inFront: true)),
                piece(
                  Offset(312 - away * 1.1 * toMachine, 378 + 20 * toMachine),
                  const Size(152, 110),
                  _image(OnboardingArt.images[1]),
                  turn: -.9 * toMachine,
                ),
              ],
              if (toReceipt > 0)
                piece(
                  // Pushes the machine out to the left.
                  Offset(_scene.width / 2 + away * (1 - toReceipt), _scene.height / 2),
                  const Size(340, 430),
                  FittedBox(child: _Receipt(tilt: lerpDouble(.16, -.05, receiptIn)!)),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _ribbon({required bool inFront}) => RepaintBoundary(
        child: CustomPaint(
          painter: RibbonPainter(inFront: inFront, phase: _reduceMotion ? null : _light),
        ),
      );

  static Widget _image(String asset) => Image.asset(
        asset,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
      );
}

/// The deposit as a paper receipt, above the places the money can go to. It is
/// a printed object, so it looks the same in dark mode and with large text.
class _Receipt extends StatelessWidget {
  const _Receipt({required this.tilt});

  final double tilt;

  static const _paper = Color(0xFFFBFAF4);

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: Theme(
        data: ThemeData.light(),
        child: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.rotate(
                angle: tilt,
                child: PhysicalShape(
                  clipper: const _TornEdge(),
                  color: _paper,
                  elevation: 10,
                  shadowColor: ReLoopColors.ink.withValues(alpha: .5),
                  child: const SizedBox(width: 244, child: _ReceiptText()),
                ),
              ),
              const SizedBox(height: 28),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Destination('GOPAY', 'GoPay'),
                  _Destination('DANA', 'DANA'),
                  _Destination('OVO', 'OVO'),
                  _Destination('BANK', 'Bank'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptText extends StatelessWidget {
  const _ReceiptText();

  static const _style = TextStyle(fontSize: 13, height: 1.3, color: ReLoopColors.ink);

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: _style,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const ReLoopLogo(height: 22),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: ReLoopRadius.brSm,
                    border: Border.all(color: ReLoopColors.ink),
                  ),
                  child: const Text(
                    'CONTOH',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Setoran tercatat',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.4),
            ),
            const SizedBox(height: 12),
            const _Line('Botol plastik', 'Rp150'),
            const _Rule(),
            const _Line('Kaleng', 'Rp150'),
            const _Rule(),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: ReLoopColors.lime,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Saldo masuk', style: TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    '+ Rp300',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.6),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.item, this.amount);

  final String item;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(child: Text(item)),
          Text(amount, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: ReLoopColors.ink.withValues(alpha: .16));
}

class _Destination extends StatelessWidget {
  const _Destination(this.provider, this.name);

  final String provider;
  final String name;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          PayoutProviderMark(provider: provider),
          const SizedBox(height: 6),
          Text(
            name,
            style: DefaultTextStyle.of(context)
                .style
                .copyWith(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// A sheet with a zigzag lower edge, as torn off a printer.
class _TornEdge extends CustomClipper<Path> {
  const _TornEdge();

  @override
  Path getClip(Size size) {
    const depth = 7.0;
    const teeth = 18;
    final step = size.width / teeth;
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - depth);
    for (var i = teeth - 1; i >= 0; i--) {
      path
        ..lineTo(step * (i + .5), size.height)
        ..lineTo(step * i, size.height - depth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge oldClipper) => false;
}
