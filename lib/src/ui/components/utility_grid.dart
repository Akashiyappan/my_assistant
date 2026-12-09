import 'package:flutter/material.dart';

import 'utility_square_card.dart';

/// Responsive 2-column square grid for displaying utility cards uniformly.
class UtilityGrid extends StatelessWidget {
  const UtilityGrid({
    super.key,
    required this.children,
    this.crossAxisSpacing = 14,
    this.mainAxisSpacing = 14,
  });

  final List<UtilitySquareCard> children;
  final double crossAxisSpacing;
  final double mainAxisSpacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680 ? 4 : 2;
        return GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: children.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: crossAxisSpacing,
            mainAxisSpacing: mainAxisSpacing,
            childAspectRatio: 1.0,
          ),
          itemBuilder: (_, index) => children[index],
        );
      },
    );
  }
}
