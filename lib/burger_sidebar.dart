import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'app_theme.dart';

class BurgerPage {
  final String label;
  final IconData icon;
  const BurgerPage(this.label, this.icon);
}

enum _Ingredient { topBun, lettuce, cheese, patty, onion, tomato, bottomBun }

class _Layer {
  final _Ingredient kind;
  final Color color;
  final Size closed;
  final Size open;
  final Size? stylizedOpen;
  final double topRadius;
  final double bottomRadius;
  final int? page;
  final Color labelColor;

  const _Layer({
    required this.kind,
    required this.color,
    required this.closed,
    required this.open,
    this.stylizedOpen,
    required this.topRadius,
    required this.bottomRadius,
    this.page,
    this.labelColor = Colors.white,
  });

  Size openSize(bool stylized) => stylized ? stylizedOpen ?? open : open;
}

const _layers = [
  _Layer(
    kind: _Ingredient.topBun,
    color: AppColors.bun,
    closed: Size(44, 14),
    open: Size(150, 34),
    topRadius: 40,
    bottomRadius: 4,
  ),
  _Layer(
    kind: _Ingredient.lettuce,
    color: AppColors.lettuce,
    closed: Size(48, 4),
    open: Size(132, 10),
    stylizedOpen: Size(156, 10),
    topRadius: 6,
    bottomRadius: 6,
  ),
  _Layer(
    kind: _Ingredient.cheese,
    color: AppColors.cheese,
    closed: Size(46, 4),
    open: Size(190, 50),
    topRadius: 4,
    bottomRadius: 4,
    page: 0,
    labelColor: Color(0xFF1F1A14),
  ),
  _Layer(
    kind: _Ingredient.patty,
    color: AppColors.patty,
    closed: Size(42, 7),
    open: Size(190, 50),
    topRadius: 10,
    bottomRadius: 10,
    page: 1,
  ),
  _Layer(
    kind: _Ingredient.onion,
    color: Color.fromARGB(255, 212, 133, 255),
    closed: Size(40, 3),
    open: Size(120, 8),
    stylizedOpen: Size(172, 8),
    topRadius: 6,
    bottomRadius: 6,
  ),
  _Layer(
    kind: _Ingredient.tomato,
    color: AppColors.tomato,
    closed: Size(44, 4),
    open: Size(190, 50),
    topRadius: 8,
    bottomRadius: 8,
    page: 2,
  ),
  _Layer(
    kind: _Ingredient.bottomBun,
    color: AppColors.bun,
    closed: Size(44, 9),
    open: Size(150, 26),
    topRadius: 4,
    bottomRadius: 16,
  ),
];

const _closedGap = 0.0;
const _openGap = 18.0;
const _arcRadius = 191.0;
const _tilt = 0.45;

List<double> _stackCenters(List<double> heights, double gap) {
  final total = heights.fold<double>(0, (a, h) => a + h) + gap * (heights.length - 1);
  var y = -total / 2;
  final centers = <double>[];
  for (final h in heights) {
    centers.add(y + h / 2);
    y += h + gap;
  }
  return centers;
}

final _closedCenters = _stackCenters([for (final l in _layers) l.closed.height], _closedGap);
final _openAngles = [
  for (final c in _stackCenters([for (final l in _layers) l.open.height], _openGap)) c / _arcRadius,
];

final _verticalExtent = [
  for (var i = 0; i < _layers.length; i++)
    (_arcRadius * math.sin(_openAngles[i])).abs() + _layers[i].open.height / 2,
].reduce(math.max);

final _horizontalExtent = [
  for (var i = 0; i < _layers.length; i++)
    _arcRadius * math.cos(_openAngles[i]) + _layers[i].open.width / 2,
].reduce(math.max);

class BurgerFanMenu extends StatefulWidget {
  final double railWidth;
  final List<BurgerPage> pages;
  final int selected;
  final bool pinned;
  final ValueChanged<int> onSelect;
  final VoidCallback onBurgerTap;
  final bool stylized;

  const BurgerFanMenu({
    super.key,
    required this.railWidth,
    required this.pages,
    required this.selected,
    required this.pinned,
    required this.onSelect,
    required this.onBurgerTap,
    this.stylized = false,
  });

  @override
  State<BurgerFanMenu> createState() => _BurgerFanMenuState();
}

class _BurgerFanMenuState extends State<BurgerFanMenu> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  bool _hover = false;
  Timer? _exitTimer;

  bool get _open => _hover || widget.pinned;

  @override
  void initState() {
    super.initState();
    if (widget.pinned) _controller.value = 1;
  }

  @override
  void didUpdateWidget(BurgerFanMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _syncAnimation() {
    if (_open) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _onEnter() {
    _exitTimer?.cancel();
    if (!_hover) {
      setState(() => _hover = true);
      _syncAnimation();
    }
  }

  void _onExit() {
    _exitTimer?.cancel();
    _exitTimer = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() => _hover = false);
      _syncAnimation();
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = AppShades.of(context).ink;
    final stylized = widget.stylized;

    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final cy = height / 2;
        final cx = widget.railWidth / 2;
        final scale = math
            .min((cy - 16) / _verticalExtent, (constraints.maxWidth - cx - 16) / _horizontalExtent)
            .clamp(0.45, 2.1)
            .toDouble();
        final closedScale = widget.railWidth / 76;
        final coverRadius = math.sqrt(
          math.pow(constraints.maxWidth, 2) + math.pow(cy, 2),
        );
        final hotspotHeight = 45 * closedScale + 40;

        return MouseRegion(
          hitTestBehavior: HitTestBehavior.deferToChild,
          onEnter: (_) => _onEnter(),
          onExit: (_) => _onExit(),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final discT = Curves.easeOutCubic.transform(t);
              final discR = (_horizontalExtent + 24) * scale * discT;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (discT > 0.01)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: stylized
                              ? _CoverPainter(Offset(cx, cy), coverRadius * discT, dark)
                              : _PlainCoverPainter(Offset(cx, cy), coverRadius * discT),
                        ),
                      ),
                    ),
                  if (discR > 1)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _HoverAreaPainter(Offset(cx, cy), discR),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    top: cy - hotspotHeight / 2,
                    width: widget.railWidth,
                    height: hotspotHeight,
                    child: Semantics(
                      button: true,
                      label: widget.pinned ? 'Unpin menu' : 'Pin menu open',
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: widget.onBurgerTap,
                          child: Center(
                            child: Opacity(
                              opacity: Curves.easeIn.transform(t),
                              child: stylized
                                  ? DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: DinerColors.cream,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: DinerColors.outline, width: 2.5),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Icon(
                                          widget.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                                          size: 24,
                                          color: DinerColors.maroon,
                                        ),
                                      ),
                                    )
                                  : Icon(
                                      widget.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                                      size: 28,
                                      color: ink.withValues(alpha: 0.75),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < _layers.length; i++)
                    _buildLayer(i, t, cx, cy, scale, closedScale, ink),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildLayer(int i, double t, double cx, double cy, double scale, double closedScale, Color ink) {
    final layer = _layers[i];
    final start = i * 0.05;
    final lt = Curves.easeOutCubic.transform(
      ((t - start) / 0.62).clamp(0.0, 1.0).toDouble(),
    );
    final angle = _openAngles[i];

    final closedCenter = Offset(cx, cy + _closedCenters[i] * closedScale);
    final openCenter = Offset(
      cx + _arcRadius * scale * math.cos(angle),
      cy + _arcRadius * scale * math.sin(angle),
    );
    final center = Offset.lerp(closedCenter, openCenter, lt)!;
    final open = layer.openSize(widget.stylized);
    final size = Size.lerp(layer.closed * closedScale, open * scale, lt)!;
    final outline = 1.2 * closedScale + (2.2 * scale - 1.2 * closedScale) * lt;

    final page = layer.page;
    final hasPage = page != null && page < widget.pages.length;
    final selected = hasPage && page == widget.selected;
    final labelOpacity = ((t - 0.55) / 0.45).clamp(0.0, 1.0).toDouble();

    final label = hasPage && labelOpacity > 0
        ? Opacity(
            opacity: labelOpacity,
            child: _Label(
              page: widget.pages[page],
              color: layer.labelColor,
              selected: selected,
              maxSize: open * scale,
              scale: scale,
              shadowed: widget.stylized,
            ),
          )
        : null;

    Widget box = widget.stylized
        ? CustomPaint(
            painter: _IngredientPainter(layer.kind, selected: selected && lt > 0.5, lift: lt, stroke: outline),
            child: SizedBox.expand(child: label),
          )
        : Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: layer.color,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(_radius(layer.topRadius, scale, closedScale, lt)),
                bottom: Radius.circular(_radius(layer.bottomRadius, scale, closedScale, lt)),
              ),
              border: selected && lt > 0.5 ? Border.all(color: ink, width: 2.5) : null,
              boxShadow: lt > 0.5
                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 6, offset: const Offset(0, 2))]
                  : null,
            ),
            child: layer.kind == _Ingredient.topBun ? const _Sesame() : label,
          );

    if (hasPage) {
      box = IgnorePointer(
        ignoring: t < 0.6,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => widget.onSelect(page),
            child: Semantics(button: true, label: widget.pages[page].label, child: box),
          ),
        ),
      );
    } else {
      box = IgnorePointer(ignoring: t < 0.6, child: box);
    }

    return Positioned(
      left: center.dx - size.width / 2,
      top: center.dy - size.height / 2,
      width: size.width,
      height: size.height,
      child: Transform.rotate(angle: angle * _tilt * lt, child: box),
    );
  }
}

double _radius(double radius, double scale, double closedScale, double t) =>
    radius * closedScale + (radius * scale - radius * closedScale) * t;

class _PlainCoverPainter extends CustomPainter {
  final Offset center;
  final double radius;
  _PlainCoverPainter(this.center, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawCircle(center, radius, Paint()..color = Colors.white.withValues(alpha: 0.3));
  }

  @override
  bool shouldRepaint(_PlainCoverPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radius != radius;
}

class _CoverPainter extends CustomPainter {
  final Offset center;
  final double radius;
  final bool dark;
  _CoverPainter(this.center, this.radius, this.dark);

  static const _tile = 64.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final circle = Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    final light = (dark ? DinerColors.darkCream : DinerColors.cream).withValues(alpha: 0.9);
    final tiles = (dark ? DinerColors.darkMaroon : DinerColors.maroon).withValues(alpha: 0.9);

    canvas.save();
    canvas.clipPath(circle);
    canvas.drawRect(Offset.zero & size, Paint()..color = light);
    final squares = Path();
    final left = math.max(0.0, center.dx - radius);
    final right = math.min(size.width, center.dx + radius);
    final top = math.max(0.0, center.dy - radius);
    final bottom = math.min(size.height, center.dy + radius);
    final firstCol = ((left - center.dx) / _tile).floor();
    final lastCol = ((right - center.dx) / _tile).ceil();
    final firstRow = ((top - center.dy) / _tile).floor();
    final lastRow = ((bottom - center.dy) / _tile).ceil();
    for (var col = firstCol; col < lastCol; col++) {
      for (var row = firstRow; row < lastRow; row++) {
        if ((col + row).isEven) {
          squares.addRect(Rect.fromLTWH(center.dx + col * _tile, center.dy + row * _tile, _tile, _tile));
        }
      }
    }
    canvas.drawPath(squares, Paint()..color = tiles);
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = DinerColors.outline.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_CoverPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radius != radius || oldDelegate.dark != dark;
}

class _HoverAreaPainter extends CustomPainter {
  final Offset center;
  final double radius;
  _HoverAreaPainter(this.center, this.radius);

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool hitTest(Offset position) =>
      position.dx >= 0 && (position - center).distance <= radius;

  @override
  bool shouldRepaint(_HoverAreaPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radius != radius;
}

class _Label extends StatelessWidget {
  final BurgerPage page;
  final Color color;
  final bool selected;
  final Size maxSize;
  final double scale;
  final bool shadowed;

  const _Label({
    required this.page,
    required this.color,
    required this.selected,
    required this.maxSize,
    required this.scale,
    this.shadowed = false,
  });

  @override
  Widget build(BuildContext context) {
    final shadows = shadowed && color.computeLuminance() > 0.5
        ? [Shadow(color: DinerColors.outline.withValues(alpha: 0.85), offset: Offset(0, 1.5 * scale))]
        : null;
    return OverflowBox(
      minWidth: 0,
      maxWidth: maxSize.width,
      minHeight: 0,
      maxHeight: maxSize.height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14 * scale),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(page.icon, size: 20 * scale, color: color, shadows: shadows),
              SizedBox(width: 10 * scale),
              Text(
                page.label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: color,
                  fontSize: 15 * scale,
                  fontWeight: shadowed
                      ? (selected ? FontWeight.w900 : FontWeight.w700)
                      : (selected ? FontWeight.w800 : FontWeight.w600),
                  shadows: shadows,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sesame extends StatelessWidget {
  const _Sesame();

  static const _spots = [
    Alignment(-0.55, 0.1),
    Alignment(-0.15, -0.35),
    Alignment(0.25, 0.15),
    Alignment(0.6, -0.25),
  ];

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        for (final a in _spots)
          Align(
            alignment: a,
            child: FractionallySizedBox(
              widthFactor: 0.07,
              heightFactor: 0.18,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

double _noise(int i) {
  final v = math.sin(i * 12.9898 + 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

Color _tone(Color color, double delta) {
  final hsl = HSLColor.fromColor(color);
  return hsl.withLightness((hsl.lightness + delta).clamp(0.0, 1.0)).toColor();
}

class _IngredientPainter extends CustomPainter {
  final _Ingredient kind;
  final bool selected;
  final double lift;
  final double stroke;

  const _IngredientPainter(this.kind, {required this.selected, required this.lift, required this.stroke});

  static const _outline = DinerColors.outline;
  static const _border = Colors.black;
  static const _onion = Color(0xFFD485FF);
  static const _seed = Color(0xFFFFF4DC);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 1 || size.height < 1) return;
    final detail = ((size.height - 8) / 18).clamp(0.0, 1.0).toDouble();
    final body = _body(size);
    final stroke = this.stroke;

    if (lift > 0) {
      canvas.drawPath(
        body.shift(Offset(0, stroke * 1.8)),
        Paint()..color = _outline.withValues(alpha: 0.35 * lift),
      );
    }
    final (top, bottom) = _fill;
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Offset.zero & size),
    );
    canvas.save();
    canvas.clipPath(body);
    _details(canvas, size, stroke, detail);
    canvas.restore();
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? stroke * 1.9 : stroke
        ..strokeJoin = StrokeJoin.round
        ..color = _border,
    );
  }

  (Color, Color) get _fill => switch (kind) {
        _Ingredient.topBun => (_tone(AppColors.bun, 0.08), _tone(AppColors.bun, -0.12)),
        _Ingredient.bottomBun => (_tone(AppColors.bun, 0.02), _tone(AppColors.bun, -0.18)),
        _Ingredient.lettuce => (_tone(AppColors.lettuce, 0.12), _tone(AppColors.lettuce, -0.12)),
        _Ingredient.cheese => (_tone(AppColors.cheese, 0.1), _tone(AppColors.cheese, -0.06)),
        _Ingredient.patty => (_tone(AppColors.patty, 0.07), _tone(AppColors.patty, -0.1)),
        _Ingredient.onion => (_tone(_onion, 0.08), _tone(_onion, -0.08)),
        _Ingredient.tomato => (_tone(AppColors.tomato, 0.08), _tone(AppColors.tomato, -0.1)),
      };

  Path _body(Size s) => switch (kind) {
        _Ingredient.topBun => _topBunPath(s),
        _Ingredient.lettuce => _lettucePath(s),
        _Ingredient.cheese => _cheesePath(s),
        _Ingredient.patty => _pattyPath(s),
        _Ingredient.onion => Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.height / 2))),
        _Ingredient.tomato => Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.height * 0.32))),
        _Ingredient.bottomBun => _bottomBunPath(s),
      };

  void _details(Canvas canvas, Size s, double stroke, double detail) {
    final w = s.width, h = s.height;
    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = math.max(h * 0.08, 1.0);

    switch (kind) {
      case _Ingredient.topBun:
        canvas.drawRect(Rect.fromLTRB(0, h * 0.82, w, h + stroke), Paint()..color = _tone(AppColors.bun, -0.24));
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.16, h * 0.52)
            ..quadraticBezierTo(w * 0.22, h * 0.14, w * 0.46, h * 0.1),
          shine,
        );
        const seeds = [
          (0.3, 0.42, -0.5),
          (0.44, 0.22, 0.25),
          (0.58, 0.44, -0.15),
          (0.7, 0.24, 0.55),
          (0.82, 0.52, -0.45),
          (0.46, 0.64, 0.4),
        ];
        final seedFill = Paint()..color = _seed;
        final seedEdge = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(stroke * 0.45, 0.6)
          ..color = _outline.withValues(alpha: 0.7);
        for (final (x, y, angle) in seeds) {
          canvas.save();
          canvas.translate(w * x, h * y);
          canvas.rotate(angle);
          final seed = Rect.fromCenter(center: Offset.zero, width: h * 0.22, height: h * 0.11);
          canvas.drawOval(seed, seedFill);
          canvas.drawOval(seed, seedEdge);
          canvas.restore();
        }
      case _Ingredient.lettuce:
        final vein = Path();
        const steps = 48;
        for (var i = 0; i <= steps; i++) {
          final x = w * 0.04 + w * 0.92 * i / steps;
          final y = _lettuceWave(s, x) + h * 0.49;
          if (i == 0) {
            vein.moveTo(x, y);
          } else {
            vein.lineTo(x, y);
          }
        }
        canvas.drawPath(
          vein,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(h * 0.08, 0.8)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = _tone(AppColors.lettuce, 0.3).withValues(alpha: 0.75),
        );
      case _Ingredient.cheese:
        canvas.drawLine(Offset(w * 0.06, h * 0.2), Offset(w * 0.34, h * 0.2), shine..color = Colors.white.withValues(alpha: 0.55));
        canvas.drawLine(Offset(w * 0.4, h * 0.2), Offset(w * 0.46, h * 0.2), shine);
        canvas.drawRect(
          Rect.fromLTRB(0, h * 0.84, w, h * 2),
          Paint()..color = _tone(AppColors.cheese, -0.1).withValues(alpha: 0.6),
        );
      case _Ingredient.patty:
        if (detail > 0) {
          final grill = Paint()
            ..strokeWidth = h * 0.1
            ..strokeCap = StrokeCap.round
            ..color = _outline.withValues(alpha: 0.22 * detail);
          for (var x = w * 0.1; x < w * 0.92; x += h * 1.1) {
            canvas.drawLine(Offset(x, h * 0.2), Offset(x + h * 0.45, h * 0.8), grill);
          }
          final count = (40 * detail).round();
          for (var i = 0; i < count; i++) {
            final light = i.isEven;
            canvas.drawCircle(
              Offset(_noise(i) * w, _noise(i + 500) * h),
              h * (0.02 + 0.025 * _noise(i + 900)),
              Paint()..color = (light ? _tone(AppColors.patty, 0.18) : _outline).withValues(alpha: 0.55),
            );
          }
        }
        canvas.drawLine(
          Offset(w * 0.14, h * 0.16),
          Offset(w * 0.5, h * 0.12),
          shine..color = Colors.white.withValues(alpha: 0.22),
        );
      case _Ingredient.onion:
        canvas.drawLine(
          Offset(w * 0.08, h * 0.32),
          Offset(w * 0.4, h * 0.32),
          shine..color = Colors.white.withValues(alpha: 0.5),
        );
      case _Ingredient.tomato:
        canvas.drawRRect(
          RRect.fromRectAndRadius((Offset.zero & s).deflate(h * 0.13), Radius.circular(h * 0.24)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(h * 0.06, 0.8)
            ..color = _tone(AppColors.tomato, 0.22).withValues(alpha: 0.7),
        );
        if (detail > 0) {
          final pulp = Paint()..color = _tone(AppColors.tomato, 0.24).withValues(alpha: 0.85 * detail);
          for (final fx in [0.075, 0.925]) {
            final c = Offset(w * fx, h * 0.5);
            canvas.drawOval(Rect.fromCenter(center: c, width: math.min(w * 0.07, h * 0.6), height: h * 0.5), pulp);
          }
        }
        canvas.drawLine(
          Offset(w * 0.16, h * 0.28),
          Offset(w * 0.34, h * 0.28),
          shine..color = Colors.white.withValues(alpha: 0.35),
        );
      case _Ingredient.bottomBun:
        canvas.drawRect(Rect.fromLTRB(0, -stroke, w, h * 0.3), Paint()..color = _tone(AppColors.bun, 0.16));
        canvas.drawLine(
          Offset(0, h * 0.3),
          Offset(w, h * 0.3),
          Paint()
            ..strokeWidth = math.max(stroke * 0.6, 0.6)
            ..color = _outline.withValues(alpha: 0.3),
        );
        canvas.drawLine(
          Offset(w * 0.12, h * 0.55),
          Offset(w * 0.3, h * 0.55),
          shine..color = Colors.white.withValues(alpha: 0.3),
        );
    }
  }

  @override
  bool shouldRepaint(_IngredientPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.selected != selected ||
      oldDelegate.lift != lift ||
      oldDelegate.stroke != stroke;
}

Path _topBunPath(Size s) {
  final w = s.width, h = s.height;
  final r = math.min(h * 0.2, w * 0.1);
  return Path()
    ..moveTo(0, h - r)
    ..cubicTo(w * 0.02, -h * 0.3, w * 0.98, -h * 0.3, w, h - r)
    ..quadraticBezierTo(w, h, w - r, h)
    ..lineTo(r, h)
    ..quadraticBezierTo(0, h, 0, h - r)
    ..close();
}

Path _bottomBunPath(Size s) {
  final w = s.width, h = s.height;
  final top = Radius.circular(math.min(h * 0.2, w * 0.06));
  final bottom = Radius.elliptical(math.min(w * 0.14, h * 1.2), h * 0.65);
  return Path()
    ..addRRect(RRect.fromRectAndCorners(
      Offset.zero & s,
      topLeft: top,
      topRight: top,
      bottomLeft: bottom,
      bottomRight: bottom,
    ));
}

double _lettuceWave(Size s, double x) {
  final w = s.width, h = s.height;
  final left = -w * 0.03, span = w * 1.06;
  final waves = math.max(3, (w / math.max(h * 2.6, 1)).round());
  final amplitude = h * 0.22;
  return amplitude + amplitude * math.sin((x - left) / span * waves * 2 * math.pi) - h * 0.21;
}

Path _lettucePath(Size s) {
  final w = s.width, h = s.height;
  final left = -w * 0.03, right = w * 1.03, span = right - left;
  final thickness = h * 0.98;
  final steps = math.max(24, (w / math.max(h * 2.6, 1)).round() * 16);
  final path = Path()..moveTo(left, _lettuceWave(s, left));
  for (var i = 1; i <= steps; i++) {
    final x = left + span * i / steps;
    path.lineTo(x, _lettuceWave(s, x));
  }
  path.quadraticBezierTo(
    right + thickness * 0.5,
    _lettuceWave(s, right) + thickness * 0.5,
    right,
    _lettuceWave(s, right) + thickness,
  );
  for (var i = steps - 1; i >= 0; i--) {
    final x = left + span * i / steps;
    path.lineTo(x, _lettuceWave(s, x) + thickness);
  }
  path.quadraticBezierTo(
    left - thickness * 0.5,
    _lettuceWave(s, left) + thickness * 0.5,
    left,
    _lettuceWave(s, left),
  );
  return path..close();
}

Path _cheesePath(Size s) {
  final w = s.width, h = s.height;
  final r = math.min(h * 0.14, w * 0.05);
  final hw = math.max(w * 0.032, 1.0);
  const drips = [(0.8, 0.5), (0.62, 0.28), (0.27, 0.62)];
  final path = Path()
    ..moveTo(r, 0)
    ..lineTo(w - r, 0)
    ..quadraticBezierTo(w, 0, w, r)
    ..lineTo(w, h - r)
    ..quadraticBezierTo(w, h, w - r, h);
  for (final (fx, fl) in drips) {
    final x = w * fx;
    final len = math.max(h * fl, hw * 1.6);
    path
      ..lineTo(x + hw * 1.8, h)
      ..quadraticBezierTo(x + hw, h, x + hw, h + hw * 0.8)
      ..lineTo(x + hw, h + len - hw)
      ..arcToPoint(Offset(x - hw, h + len - hw), radius: Radius.circular(hw))
      ..lineTo(x - hw, h + hw * 0.8)
      ..quadraticBezierTo(x - hw, h, x - hw * 1.8, h);
  }
  return path
    ..lineTo(r, h)
    ..quadraticBezierTo(0, h, 0, h - r)
    ..lineTo(0, r)
    ..quadraticBezierTo(0, 0, r, 0)
    ..close();
}

Path _pattyPath(Size s) {
  final w = s.width, h = s.height;
  final r = math.min(h * 0.42, w * 0.2);
  final run = w - 2 * r;
  final n = math.max(4, (run / math.max(h * 0.45, 1)).round());
  final seg = run / n;
  final jitter = h * 0.07;
  double bump(int i) => jitter * (_noise(i) - 0.5) * 2;
  final path = Path()..moveTo(r, 0);
  for (var i = 1; i <= n; i++) {
    final x = r + seg * i;
    path.quadraticBezierTo(x - seg / 2, bump(i + 40), x, i == n ? 0.0 : bump(i));
  }
  path.arcToPoint(Offset(w - r, h), radius: Radius.elliptical(r, h / 2));
  for (var i = 1; i <= n; i++) {
    final x = w - r - seg * i;
    path.quadraticBezierTo(x + seg / 2, h + bump(i + 120), x, i == n ? h : h + bump(i + 80));
  }
  path.arcToPoint(Offset(r, 0), radius: Radius.elliptical(r, h / 2));
  return path..close();
}