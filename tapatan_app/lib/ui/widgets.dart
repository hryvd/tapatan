import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/lucide_icons.dart';
import 'tokens.dart';

// ───────────────────────── Press animation ─────────────────────────
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final HitTestBehavior behavior;
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = .97,
    this.behavior = HitTestBehavior.opaque,
  });
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// ───────────────────────── Light Frosted Glass Surfaces ─────────────────────────
enum GlassKind { glass, strong, tint, pill }

class Glass extends StatelessWidget {
  final Widget? child;
  final GlassKind kind;
  final double? radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width, height;
  final Color? fill;
  final BorderRadiusGeometry? borderRadius;
  final bool blur;
  const Glass({
    super.key,
    this.child,
    this.kind = GlassKind.glass,
    this.radius,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.fill,
    this.borderRadius,
    this.blur = true,
  });

  @override
  Widget build(BuildContext context) {
    late double r;
    late double sigma;
    late Color color;
    Gradient? gradient;
    late Color borderColor;
    late List<BoxShadow> shadow;

    switch (kind) {
      case GlassKind.glass:
        r = T.rGlass;
        color = T.surface;
        sigma = 10;
        borderColor = T.surfaceBorder;
        shadow = T.glassShadow;
        break;
      case GlassKind.strong:
        r = T.rStrong;
        color = T.surfaceStrong;
        sigma = 12;
        borderColor = T.glassStrongBorder;
        shadow = T.strongShadow;
        break;
      case GlassKind.tint:
        r = T.rGlass;
        color = T.surfaceTint;
        gradient = T.tintGradient;
        sigma = 10;
        borderColor = T.tintBorder;
        shadow = T.tintShadow;
        break;
      case GlassKind.pill:
        r = 999;
        color = T.surfacePill;
        sigma = 8;
        borderColor = T.glassPillBorder;
        shadow = T.pillShadow;
        break;
    }
    if (radius != null) r = radius!;
    if (fill != null) {
      color = fill!;
      gradient = null;
    }
    final br = borderRadius ?? BorderRadius.circular(r);

    Widget inner = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: br,
        color: gradient == null ? color : null,
        gradient: gradient,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: child,
    );

    if (blur) {
      inner = ClipRRect(
        borderRadius: br,
        clipBehavior: Clip.antiAlias,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: inner,
        ),
      );
    }

    Widget out = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: shadow,
      ),
      child: inner,
    );

    if (margin != null) {
      out = Padding(padding: margin!, child: out);
    }
    return out;
  }
}

// ───────────────────────── Buttons & Tactile Controls ─────────────────────────
enum BtnVariant { primary, glass, danger }

BoxDecoration _btnDecoration(BtnVariant variant) {
  switch (variant) {
    case BtnVariant.primary:
      return BoxDecoration(
        borderRadius: BorderRadius.circular(T.rBtn),
        gradient: T.btnLiquidGradient,
        boxShadow: T.btnShadow,
      );
    case BtnVariant.glass:
      return BoxDecoration(
        borderRadius: BorderRadius.circular(T.rBtn),
        color: T.skyPale,
        border: Border.all(color: T.skyBorder),
      );
    case BtnVariant.danger:
      return BoxDecoration(
        borderRadius: BorderRadius.circular(T.rBtn),
        color: T.redPale,
        border: Border.all(color: T.redBorder),
      );
  }
}

Color _btnForeground(BtnVariant variant) {
  switch (variant) {
    case BtnVariant.primary:
      return Colors.white;
    case BtnVariant.glass:
      return T.skyText;
    case BtnVariant.danger:
      return T.red500;
  }
}

class Btn extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool disabled;
  final BtnVariant variant;
  final double? width;
  final EdgeInsetsGeometry padding;
  const Btn({
    super.key,
    required this.child,
    this.onTap,
    this.disabled = false,
    this.variant = BtnVariant.primary,
    this.width,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  factory Btn.text(
    String label, {
    Key? key,
    VoidCallback? onTap,
    bool disabled = false,
    BtnVariant variant = BtnVariant.primary,
    double? width,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 20),
  }) =>
      Btn(
        key: key,
        onTap: onTap,
        disabled: disabled,
        variant: variant,
        width: width,
        padding: padding,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final fg = _btnForeground(variant);
    final isOff = disabled || onTap == null;
    return Opacity(
      opacity: isOff ? .4 : 1,
      child: PressScale(
        onTap: isOff ? null : onTap,
        child: Container(
          width: width,
          height: T.btnH,
          padding: padding,
          alignment: Alignment.center,
          decoration: _btnDecoration(variant),
          child: DefaultTextStyle(
            style: T.btn.copyWith(color: fg),
            child: IconTheme(
              data: IconThemeData(color: fg, size: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [Flexible(child: child)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Press-and-hold confirmation button matching `HoldButton` in `ui.tsx`.
class HoldButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onConfirm;
  final VoidCallback? onShortTap;
  final int holdMs;
  final bool disabled;
  final BtnVariant variant;
  final double? width;
  final EdgeInsetsGeometry padding;

  const HoldButton({
    super.key,
    required this.child,
    required this.onConfirm,
    this.onShortTap,
    this.holdMs = 800,
    this.disabled = false,
    this.variant = BtnVariant.primary,
    this.width,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _holding = false;
  bool _confirmed = false;
  DateTime? _startedAt;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.holdMs),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_confirmed && _holding) {
          _confirmed = true;
          setState(() => _holding = false);
          HapticFeedback.mediumImpact();
          widget.onConfirm();
        }
      });
  }

  @override
  void didUpdateWidget(HoldButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdMs != widget.holdMs) {
      _ctrl.duration = Duration(milliseconds: widget.holdMs);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _begin() {
    if (widget.disabled || _holding) return;
    _confirmed = false;
    _startedAt = DateTime.now();
    setState(() => _holding = true);
    _ctrl.forward(from: 0);
  }

  void _end({required bool cancelled}) {
    if (!_holding && !_ctrl.isAnimating) return;
    final elapsed = _startedAt != null
        ? DateTime.now().difference(_startedAt!).inMilliseconds
        : widget.holdMs;
    _ctrl.reset();
    final wasHolding = _holding;
    setState(() => _holding = false);
    if (!cancelled && wasHolding && !_confirmed && elapsed < 240) {
      widget.onShortTap?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = _btnForeground(widget.variant);
    final fillColor = widget.variant == BtnVariant.primary
        ? T.white(.25)
        : widget.variant == BtnVariant.danger
            ? T.op(T.red500, .20)
            : T.op(T.teal, .18);

    return Opacity(
      opacity: widget.disabled ? .4 : 1.0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.disabled ? null : (_) => _begin(),
        onTapUp: widget.disabled ? null : (_) => _end(cancelled: false),
        onTapCancel: widget.disabled ? null : () => _end(cancelled: true),
        child: AnimatedScale(
          scale: _holding ? 0.985 : 1.0,
          duration: const Duration(milliseconds: 140),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(T.rBtn),
            child: Container(
              width: widget.width,
              height: T.btnH,
              decoration: _btnDecoration(widget.variant),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _ctrl,
                      builder: (_, _) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: _holding ? _ctrl.value : 0.0,
                          heightFactor: 1.0,
                          child: ColoredBox(color: fillColor),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: widget.padding,
                    child: DefaultTextStyle(
                      style: T.btn.copyWith(color: fg),
                      child: IconTheme(
                        data: IconThemeData(color: fg, size: 17),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 8,
                          children: [Flexible(child: widget.child)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Swipe-to-confirm pill slider matching `SlideToConfirm` in `ui.tsx`.
class SlideToConfirm extends StatefulWidget {
  final String label;
  final VoidCallback onConfirm;
  final bool disabled;

  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirm,
    this.disabled = false,
  });

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm>
    with SingleTickerProviderStateMixin {
  double _dragX = 0;
  bool _done = false;
  late final AnimationController _snapCtrl;
  double _snapFrom = 0;
  double _snapTo = 0;

  @override
  void initState() {
    super.initState();
    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        setState(() {
          _dragX = lerpDouble(_snapFrom, _snapTo, Curves.easeOutCubic.transform(_snapCtrl.value))!;
        });
      });
  }

  @override
  void didUpdateWidget(SlideToConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.disabled && !oldWidget.disabled) {
      _snapCtrl.stop();
      setState(() {
        _dragX = 0;
        _done = false;
      });
    }
  }

  @override
  void dispose() {
    _snapCtrl.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    _snapFrom = _dragX;
    _snapTo = target;
    _snapCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final trackW = constraints.maxWidth.isFinite ? constraints.maxWidth : 280.0;
        const handleSize = 46.0;
        const pad = 4.0;
        final maxDrag = (trackW - handleSize - pad * 2).clamp(0.0, 600.0);
        final ratio = maxDrag > 0 ? (_dragX / maxDrag).clamp(0.0, 1.0) : 0.0;
        final labelOpacity = (1.0 - ratio * 1.8).clamp(0.12, 1.0);

        return Opacity(
          opacity: widget.disabled ? 0.45 : 1.0,
          child: Semantics(
            label: widget.label,
            button: true,
            child: Container(
              height: 54,
              width: double.infinity,
              padding: const EdgeInsets.all(pad),
              decoration: BoxDecoration(
                color: const Color(0xFFE2EEF3),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: T.op(T.sky, .20)),
              ),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // Progressive teal/sky fill trail
                  Container(
                    width: (handleSize + _dragX).clamp(handleSize, trackW - pad * 2),
                    height: handleSize,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: const LinearGradient(
                        colors: [
                          Color.fromRGBO(13, 148, 136, .22),
                          Color.fromRGBO(20, 184, 166, .24),
                          Color.fromRGBO(14, 165, 233, .28),
                        ],
                      ),
                    ),
                  ),
                  // Center label
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: labelOpacity,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 40, right: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  _done ? 'Confirmed' : widget.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(13, w: T.w700, color: T.skyText),
                                ),
                              ),
                              if (!_done) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  LucideIcons.chevronRight,
                                  size: 14,
                                  color: T.op(T.skyText, .7),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Draggable knob
                  Transform.translate(
                    offset: Offset(_dragX, 0),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (widget.disabled || _done)
                          ? null
                          : (_) => _snapCtrl.stop(),
                      onHorizontalDragUpdate: (widget.disabled || _done)
                          ? null
                          : (d) {
                              setState(() {
                                _dragX = (_dragX + d.delta.dx).clamp(0.0, maxDrag);
                              });
                            },
                      onHorizontalDragEnd: (widget.disabled || _done)
                          ? null
                          : (_) {
                              if (maxDrag > 0 && _dragX >= maxDrag * 0.76) {
                                _animateTo(maxDrag);
                                setState(() => _done = true);
                                HapticFeedback.mediumImpact();
                                widget.onConfirm();
                                Future.delayed(const Duration(milliseconds: 450), () {
                                  if (!mounted) return;
                                  setState(() => _done = false);
                                  _animateTo(0);
                                });
                              } else {
                                _animateTo(0);
                              }
                            },
                      onTap: (widget.disabled || _done) ? null : () {},
                      child: Container(
                        width: handleSize,
                        height: handleSize,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: T.btnLiquidGradient,
                          boxShadow: T.pillShadow,
                        ),
                        child: Icon(
                          _done ? LucideIcons.check : LucideIcons.chevronRight,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Circular glass-pill icon button (light surface with dark icon).
class GlassIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? color;
  const GlassIconBtn({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 36,
    this.iconSize = 16,
    this.color,
  });
  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        child: Glass(
          kind: GlassKind.pill,
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: color ?? T.ink),
        ),
      );
}

// ───────────────────────── Inputs ─────────────────────────
class Field extends StatefulWidget {
  final String label;
  final bool mono;
  final TextEditingController? controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final Widget? suffix;
  final bool enabled;
  final String? initialValue;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  const Field({
    super.key,
    required this.label,
    this.mono = false,
    this.controller,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.maxLength,
    this.suffix,
    this.enabled = true,
    this.initialValue,
    this.textInputAction,
    this.focusNode,
  });
  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late final FocusNode _node = widget.focusNode ?? FocusNode();
  bool _focus = false;
  @override
  void initState() {
    super.initState();
    _node.addListener(() => setState(() => _focus = _node.hasFocus));
  }

  @override
  void dispose() {
    if (widget.focusNode == null) _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.mono ? T.mono(14) : T.text(14);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text(widget.label, style: T.label),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: T.fieldH,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _focus ? T.inputFillFocus : T.inputFill,
              borderRadius: BorderRadius.circular(T.rField),
              border: _focus ? Border.all(color: T.inputBorderFocus, width: 1.5) : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextFormField(
                    focusNode: _node,
                    controller: widget.controller,
                    initialValue: widget.controller == null ? widget.initialValue : null,
                    obscureText: widget.obscure,
                    keyboardType: widget.keyboardType,
                    onChanged: widget.onChanged,
                    onFieldSubmitted: widget.onSubmitted,
                    inputFormatters: widget.inputFormatters,
                    maxLength: widget.maxLength,
                    enabled: widget.enabled,
                    textInputAction: widget.textInputAction,
                    cursorColor: T.teal,
                    style: style,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      counterText: '',
                      hintText: widget.hint,
                      hintStyle: style.copyWith(color: T.inkFaint),
                    ),
                  ),
                ),
                if (widget.suffix != null) widget.suffix!,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Toggle extends StatelessWidget {
  final bool on;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? hint;
  const Toggle({
    super.key,
    required this.on,
    required this.onChanged,
    required this.label,
    this.hint,
  });
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!on),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: T.text(13, w: T.w600)),
                    if (hint != null) Text(hint!, style: T.text(11, color: T.inkSubtle)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 46,
                height: 28,
                decoration: BoxDecoration(
                  color: on ? T.tealBright : T.slate300,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 150),
                      top: 2,
                      left: on ? 20 : 2,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: T.pillShadow,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// 3-col light-mode numpad (h-52, radius 18).
class Numpad extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final int max;
  const Numpad({super.key, required this.value, required this.onChanged, this.max = 6});
  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      mainAxisExtent: T.keyH,
      children: [
        for (final k in keys)
          k.isEmpty
              ? const SizedBox()
              : PressScale(
                  scale: .92,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(
                      k == '⌫'
                          ? (value.isEmpty ? value : value.substring(0, value.length - 1))
                          : (value.length < max ? value + k : value),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(T.rKey),
                      border: Border.all(color: T.surfaceBorder),
                      boxShadow: T.pillShadow,
                    ),
                    child: Center(
                      child: k == '⌫'
                          ? const Icon(LucideIcons.delete, size: 20, color: T.inkSub)
                          : Text(k, style: T.text(20, w: T.w700, color: T.ink)),
                    ),
                  ),
                ),
      ],
    );
  }
}

/// Chip-pad PIN indicators (gold idle pads -> glowing teal active pads matching `ui.tsx`).
class PinDots extends StatelessWidget {
  final int n;
  final int max;
  const PinDots({super.key, required this.n, this.max = 6});
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$n of $max digits entered',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < max; i++)
                Builder(builder: (_) {
                  final active = i < n;
                  return AnimatedScale(
                    duration: const Duration(milliseconds: 180),
                    scale: active ? 1.05 : 1.0,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: EdgeInsets.only(left: i == 0 ? 0 : 10),
                      width: 24,
                      height: 16,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                        gradient: active
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [T.tealLight, T.tealBright, T.teal],
                              )
                            : const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0x6BFEF3C7),
                                  Color(0x6BEAB308),
                                  Color(0x6BFDE68A),
                                ],
                              ),
                        border: active
                            ? null
                            : Border.all(color: const Color(0x59D4A63A), width: 0.8),
                        boxShadow: active
                            ? [
                                BoxShadow(
                                  color: T.op(T.tealBright, .28),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      );
}

// ───────────────────────── Small pieces ─────────────────────────
class Badge2 extends StatelessWidget {
  final String text;
  final Color color;
  final Color? textColor;
  final bool mono;
  final double fontSize;
  const Badge2(
    this.text, {
    super.key,
    this.color = T.teal,
    this.textColor,
    this.mono = true,
    this.fontSize = 9.5,
  });
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: T.op(color, .14),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          text,
          style: (mono ? T.mono(fontSize, w: T.w700) : T.text(fontSize, w: T.w700))
              .copyWith(color: textColor ?? T.tealDark),
        ),
      );
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.text(16, w: T.w800),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      );
}

class LinkText extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const LinkText(this.text, {super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: T.text(11.5, w: T.w600, color: T.inkSubtle).copyWith(
            decoration: TextDecoration.underline,
            decorationColor: T.inkSubtle,
          ),
        ),
      );
}

// ───────────────────────── Airy Light Aurora Background ─────────────────────────
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(
          child: ColoredBox(
            color: T.bg,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.85, -0.88),
                      radius: 0.95,
                      colors: [Color(0x3338BDF8), Color(0x0038BDF8)],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(-0.88, 0.72),
                      radius: 0.90,
                      colors: [Color(0x2814B8A6), Color(0x0014B8A6)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

// ───────────────────────── Apple Light Liquid Glass Bottom Nav ─────────────────────────
class NavTab {
  final String label;
  final IconData icon;
  const NavTab(this.label, this.icon);
}

const kNavTabs = [
  NavTab('Home', LucideIcons.home),
  NavTab('Cards', LucideIcons.creditCard),
  NavTab('Sar-E', LucideIcons.store),
  NavTab('Analytics', LucideIcons.barChart2),
  NavTab('Profile', LucideIcons.user),
];

class AppBottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<NavTab> tabs;
  const AppBottomNav({
    super.key,
    required this.index,
    required this.onTap,
    this.tabs = kNavTabs,
  });

  static Widget positioned({
    required int index,
    required ValueChanged<int> onTap,
    List<NavTab> tabs = kNavTabs,
  }) =>
      Positioned(
        left: 20,
        right: 20,
        bottom: 14,
        child: SafeArea(
          top: false,
          child: AppBottomNav(index: index, onTap: onTap, tabs: tabs),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final n = tabs.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(T.rNav),
        boxShadow: T.navShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(T.rNav),
        clipBehavior: Clip.antiAlias,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: T.navFill,
              borderRadius: BorderRadius.circular(T.rNav),
            ),
            child: LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth / n;
              return SizedBox(
                height: 50,
                child: Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      left: w * index,
                      width: w,
                      top: 0,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: T.navLensGradient,
                          borderRadius: BorderRadius.circular(T.rNavItem),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < n; i++)
                          Expanded(
                            child: Semantics(
                              label: tabs[i].label,
                              button: true,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onTap(i),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AnimatedScale(
                                      duration: const Duration(milliseconds: 200),
                                      scale: i == index ? 1.08 : 1.0,
                                      child: Icon(
                                        tabs[i].icon,
                                        size: 21,
                                        color: i == index ? T.teal : T.inkSub,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      tabs[i].label,
                                      style: T.text(
                                        9.5,
                                        w: i == index ? T.w700 : T.w600,
                                        color: i == index ? T.teal : T.inkSub,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration duration;
  const FadeSlideIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
  });
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: duration,
        curve: Curves.easeOut,
        builder: (_, v, c) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: c),
        ),
        child: child,
      );
}

// ───────────────────────── Sheet ─────────────────────────
Future<T2?> showAppSheet<T2>(
  BuildContext context, {
  required String title,
  required Widget child,
  bool tall = false,
}) {
  return showGeneralDialog<T2>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (ctx, a, b) => _SheetBody(title: title, tall: tall, child: child),
    transitionBuilder: (ctx, a, b, child) {
      final curved = CurvedAnimation(
        parent: a,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(ctx).maybePop(),
              child: FadeTransition(
                opacity: curved,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: ColoredBox(color: T.inkOp(.35)),
                ),
              ),
            ),
          ),
          SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
            child: child,
          ),
        ],
      );
    },
  );
}

class _SheetBody extends StatelessWidget {
  final String title;
  final Widget child;
  final bool tall;
  const _SheetBody({required this.title, required this.child, required this.tall});
  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * .88;
    final kb = MediaQuery.of(context).viewInsets.bottom;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: kb),
        child: ConstrainedBox(
          constraints: tall ? BoxConstraints.tightFor(height: h) : BoxConstraints(maxHeight: h),
          child: Material(
            type: MaterialType.transparency,
            child: Glass(
              kind: GlassKind.strong,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
              child: Column(
                mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: T.slate300,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.text(17, w: T.w800),
                          ),
                        ),
                        const SizedBox(width: 8),
                        PressScale(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: T.inputFill,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(LucideIcons.x, size: 16, color: T.inkSub),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    fit: tall ? FlexFit.tight : FlexFit.loose,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Top Floating Dark-Ink Pill Toast ─────────────────────────
OverlayEntry? _toast;
Timer? _toastTimer;

void showToast(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration? duration,
}) {
  _toastTimer?.cancel();
  _toast?.remove();
  final overlay = Overlay.of(context, rootOverlay: true);
  final top = MediaQuery.of(context).padding.top + 52;
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      top: top,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              builder: (_, v, c) => Opacity(
                opacity: v,
                child: Transform.translate(offset: Offset(0, -18 * (1 - v)), child: c),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: isError ? T.red500 : T.ink,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: T.strongShadow,
                  ),
                  child: isError
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.alertCircle, size: 15, color: Colors.white),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                message,
                                style: T.text(12, w: T.w600, color: Colors.white, height: 1.35),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          message,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.text(12, w: T.w600, color: Colors.white),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  _toast = entry;
  overlay.insert(entry);
  _toastTimer = Timer(
    duration ?? Duration(milliseconds: isError ? 3200 : 2200),
    () {
      entry.remove();
      if (_toast == entry) _toast = null;
    },
  );
}

// ───────────────────────── Light-Mode NFC Tap Overlay ─────────────────────────
class NfcTap extends StatefulWidget {
  final String title;
  final List<String> apdu;
  final VoidCallback onSuccess;
  final VoidCallback onCancel;
  final String doneLabel;
  final Widget? successNode;
  const NfcTap({
    super.key,
    required this.title,
    required this.apdu,
    required this.onSuccess,
    required this.onCancel,
    this.doneLabel = 'Done',
    this.successNode,
  });
  @override
  State<NfcTap> createState() => _NfcTapState();
}

enum _Phase { scan, verify, ok, fail }

class _NfcTapState extends State<NfcTap> with TickerProviderStateMixin {
  _Phase phase = _Phase.scan;
  int step = 0, left = 5;
  bool forceFail = false;
  Timer? _t;
  late final AnimationController _ring;
  late final AnimationController _shake;
  late final AnimationController _dash;

  @override
  void initState() {
    super.initState();
    _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
    _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _dash = AnimationController(vsync: this, duration: const Duration(seconds: 5));
    _enter();
  }

  @override
  void dispose() {
    _t?.cancel();
    _ring.dispose();
    _shake.dispose();
    _dash.dispose();
    super.dispose();
  }

  void _set(_Phase p) {
    if (!mounted) return;
    setState(() => phase = p);
    _enter();
  }

  void _enter() {
    _t?.cancel();
    switch (phase) {
      case _Phase.scan:
        _t = Timer(const Duration(milliseconds: 2400), () {
          if (forceFail) {
            forceFail = false;
            left = 5;
            _shake.forward(from: 0);
            _dash.forward(from: 0);
            _set(_Phase.fail);
          } else {
            step = 0;
            _set(_Phase.verify);
          }
        });
        break;
      case _Phase.verify:
        _tickVerify();
        break;
      case _Phase.fail:
        _tickFail();
        break;
      case _Phase.ok:
        break;
    }
  }

  void _tickVerify() {
    if (step < widget.apdu.length) {
      _t = Timer(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        setState(() => step++);
        _tickVerify();
      });
    } else {
      _t = Timer(const Duration(milliseconds: 400), () => _set(_Phase.ok));
    }
  }

  void _tickFail() {
    if (left <= 0) {
      _set(_Phase.scan);
      return;
    }
    _t = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() => left--);
      _tickFail();
    });
  }

  @override
  Widget build(BuildContext context) {
    final fail = phase == _Phase.fail, ok = phase == _Phase.ok;
    final tone = fail ? T.red400 : ok ? T.teal : T.skyDeep;
    final title = ok
        ? 'Approved'
        : fail
            ? 'Unauthorized Card'
            : phase == _Phase.verify
                ? 'Verifying…'
                : widget.title;

    return Material(
      type: MaterialType.transparency,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            color: T.op(T.bg, .95),
            padding: EdgeInsets.fromLTRB(24, MediaQuery.of(context).padding.top + 40, 24, 32),
            child: Stack(
              children: [
                Column(
                  children: [
                    Text(
                      'ISO 14443-4 · JCOP4 J3R150',
                      style: T.mono(11, color: T.inkSubtle, ls: 1.1),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: T.text(22, w: T.w800),
                    ),
                    Expanded(
                      child: AnimatedBuilder(
                        animation: _shake,
                        builder: (_, c) {
                          final v = _shake.value;
                          final dx = fail && _shake.isAnimating
                              ? (v < .2
                                  ? -8 * v / .2
                                  : v < .4
                                      ? -8 + 16 * (v - .2) / .2
                                      : v < .6
                                          ? 8 - 16 * (v - .4) / .2
                                          : v < .8
                                              ? -8 + 16 * (v - .6) / .2
                                              : 8 * (1 - v) / .2)
                              : 0.0;
                          return Transform.translate(offset: Offset(dx, 0), child: c);
                        },
                        child: Center(
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              if (!fail && !ok)
                                for (var i = 0; i < 3; i++)
                                  AnimatedBuilder(
                                    animation: _ring,
                                    builder: (_, _) {
                                      final p = ((_ring.value * 2.4 - i * .8) / 2.4) % 1.0;
                                      final pp = p < 0 ? p + 1 : p;
                                      final eased = Curves.easeOut.transform(pp);
                                      return Opacity(
                                        opacity: .75 * (1 - eased),
                                        child: Transform.scale(
                                          scale: .4 + 1.2 * eased,
                                          child: Container(
                                            width: 208,
                                            height: 208,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(color: tone, width: 2),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              if (fail)
                                SizedBox(
                                  width: 224,
                                  height: 224,
                                  child: AnimatedBuilder(
                                    animation: _dash,
                                    builder: (_, _) => CustomPaint(painter: _RingPainter(_dash.value)),
                                  ),
                                ),
                              AnimatedScale(
                                scale: ok ? 1.08 : 1,
                                duration: const Duration(milliseconds: 250),
                                child: Container(
                                  width: 128,
                                  height: 128,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white,
                                    border: Border.all(color: T.surfaceBorder),
                                    boxShadow: T.strongShadow,
                                  ),
                                  child: Icon(
                                    ok
                                        ? LucideIcons.check
                                        : fail
                                            ? LucideIcons.shieldAlert
                                            : LucideIcons.nfc,
                                    size: 56,
                                    color: tone,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    _bottom(fail, ok),
                  ],
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: GlassIconBtn(
                    icon: LucideIcons.x,
                    size: 36,
                    color: T.inkSub,
                    onTap: widget.onCancel,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottom(bool fail, bool ok) {
    switch (phase) {
      case _Phase.scan:
        return Column(
          children: [
            Text(
              'Hold your tap@tan card to the back of your phone',
              textAlign: TextAlign.center,
              style: T.text(13, color: T.inkSub),
            ),
            const SizedBox(height: 12),
            LinkText(
              'Demo: simulate unauthorized card',
              onTap: () => setState(() => forceFail = true),
            ),
          ],
        );
      case _Phase.verify:
        return Column(
          children: [
            Text(
              'Securely verifying your JCOP4 card…',
              style: T.text(13, color: T.inkSub),
            ),
            const SizedBox(height: 6),
            Text(
              widget.apdu[step.clamp(0, widget.apdu.length - 1)],
              textAlign: TextAlign.center,
              style: T.mono(11, w: T.w600, color: T.skyDeep),
            ),
          ],
        );
      case _Phase.fail:
        return Column(
          children: [
            Text('Trying again in ${left}s…', style: T.text(12, color: T.inkSubtle)),
            const SizedBox(height: 12),
            Btn(
              variant: BtnVariant.glass,
              width: double.infinity,
              onTap: () => _set(_Phase.scan),
              child: Text('Retry Now (${left}s)'),
            ),
          ],
        );
      case _Phase.ok:
        return Column(
          children: [
            if (widget.successNode != null) widget.successNode!,
            const SizedBox(height: 12),
            Btn(width: double.infinity, onTap: widget.onSuccess, child: Text(widget.doneLabel)),
          ],
        );
    }
  }
}

class _RingPainter extends CustomPainter {
  final double p;
  _RingPainter(this.p);
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width * .45;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * .03
        ..color = T.inkOp(.1),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .03
      ..strokeCap = StrokeCap.round
      ..color = T.amber500;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -1.5708, 6.2832 * (1 - p), false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.p != p;
}

Future<bool?> showNfcTap(
  BuildContext context, {
  required String title,
  required List<String> apdu,
  String doneLabel = 'Done',
  Widget? successNode,
}) {
  return Navigator.of(context, rootNavigator: true).push<bool>(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (ctx, a, b) => FadeTransition(
        opacity: a,
        child: NfcTap(
          title: title,
          apdu: apdu,
          doneLabel: doneLabel,
          successNode: successNode,
          onSuccess: () => Navigator.of(ctx).pop(true),
          onCancel: () => Navigator.of(ctx).pop(false),
        ),
      ),
    ),
  );
}
