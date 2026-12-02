import 'package:flutter/material.dart';

class GlassButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final List<Color>? gradientColors;
  final bool isLoading;
  final bool isSecondary;
  final EdgeInsetsGeometry padding;

  const GlassButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.gradientColors,
    this.isLoading = false,
    this.isSecondary = false,
    this.padding = const EdgeInsets.symmetric(vertical: 16),
  });

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disabled = widget.onPressed == null || widget.isLoading;

    final bool isSecondary = widget.isSecondary;
    final BoxDecoration deco = widget.gradientColors != null && widget.gradientColors!.isNotEmpty
        ? BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(colors: widget.gradientColors!),
          )
        : isSecondary
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: const Color(0xFFE0F2FE),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              )
            : BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0D9488), Color(0xFF0EA5E9)],
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(13, 148, 136, .32),
                    blurRadius: 18,
                    spreadRadius: -6,
                    offset: Offset(0, 8),
                  ),
                ],
              );
    final Color fg = isSecondary ? const Color(0xFF0369A1) : Colors.white;

    Widget buttonContent = widget.isLoading
        ? SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        : widget.child;

    return GestureDetector(
      onTapDown: disabled ? null : (_) => _controller.forward(),
      onTapUp: disabled
          ? null
          : (_) {
              _controller.reverse();
              widget.onPressed?.call();
            },
      onTapCancel: disabled ? null : () => _controller.reverse(),
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) => Transform.scale(
          scale: _scaleAnimation.value,
          child: child,
        ),
        child: Opacity(
          opacity: disabled ? 0.45 : 1.0,
          child: Container(
            width: double.infinity,
            padding: widget.padding,
            decoration: deco,
            child: Center(
              child: DefaultTextStyle(
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
                child: buttonContent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
