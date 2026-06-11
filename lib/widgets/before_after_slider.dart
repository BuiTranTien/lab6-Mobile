import 'package:flutter/material.dart';

class BeforeAfterSlider extends StatefulWidget {
  final Widget before;
  final Widget after;
  final double height;

  const BeforeAfterSlider({
    super.key,
    required this.before,
    required this.after,
    this.height = 360.0,
  });

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  double _dragPercent = 0.5;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final clipWidth = width * _dragPercent;

        return Container(
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.25),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              // Underneath: Original image ("Before")
              Positioned.fill(child: widget.before),

              // On Top: Processed image ("After"), clipped horizontally
              Positioned.fill(
                child: ClipRect(
                  clipper: _HorizontalClipper(clipWidth),
                  child: widget.after,
                ),
              ),

              // Drag Handle Line
              Positioned(
                top: 0,
                bottom: 0,
                left: clipWidth - 1,
                child: Container(
                  width: 2,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.5),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),

              // Drag Handle Button
              Positioned(
                top: widget.height / 2 - 22,
                left: clipWidth - 22,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _dragPercent = (_dragPercent + details.primaryDelta! / width).clamp(0.05, 0.95);
                    });
                  },
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeLeftRight,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(
                          color: Colors.indigo.shade300,
                          width: 2,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.swap_horiz_rounded,
                          color: Colors.indigo,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Labels
              Positioned(
                top: 12,
                left: 12,
                child: _buildLabel("FILTERED", Colors.indigo.shade600),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: _buildLabel("ORIGINAL", Colors.grey.shade800.withOpacity(0.9)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLabel(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.85),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 0.5),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _HorizontalClipper extends CustomClipper<Rect> {
  final double width;
  _HorizontalClipper(this.width);

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(0, 0, width, size.height);
  }

  @override
  bool shouldReclip(_HorizontalClipper oldClipper) {
    return oldClipper.width != width;
  }
}
