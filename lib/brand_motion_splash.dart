import 'package:flutter/material.dart';

/// A seamless horizontal brand loop: the official SokoLink logo leads while
/// a rhinoceros follows it from behind. The existing SVG logo is never altered.
class SokoLinkBrandLoop extends StatelessWidget {
  const SokoLinkBrandLoop({super.key, required this.controller});
  final Animation<double> controller;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const logoSize = 112.0;
      const rhinoSize = 54.0;
      const groupWidth = 188.0;
      const gap = 42.0;
      final travel = constraints.maxWidth + groupWidth;
      final copies = (constraints.maxWidth / (groupWidth + gap)).ceil() + 3;
      return ClipRect(
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final offset = controller.value * (groupWidth + gap);
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (var i = -1; i < copies; i++)
                  Builder(builder: (context) {
                    final left = ((offset + i * (groupWidth + gap)) % travel) - groupWidth;
                    return Positioned(
                      left: left,
                      top: constraints.maxHeight * .43 - logoSize / 2,
                      width: groupWidth,
                      height: logoSize,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 0,
                            top: 25,
                            child: const Text('🦏', style: TextStyle(fontSize: rhinoSize, height: 1)),
                          ),
                          Positioned(
                            left: 72,
                            top: 0,
                            child: SokoLinkLogo(size: logoSize),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            );
          },
        ),
      );
    },
  );
}
