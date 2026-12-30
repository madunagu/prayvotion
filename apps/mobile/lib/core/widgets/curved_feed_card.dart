import 'package:flutter/material.dart';

/// A large feed card whose slot is shorter than the card itself.
///
/// The [Align] height-factor trick makes the feed cascade like a stack without
/// using a Stack: each card after the first gets a slot [overlap] shorter than
/// the card, and `Align(alignment: bottomCenter, heightFactor: (H-overlap)/H)`
/// pushes the card's overflow upward so consecutive cards overlap by exactly
/// that amount in a normal lazy list. The only curved corner is the
/// bottom-left (80dp); the other corners are square.
class CurvedFeedCard extends StatelessWidget {
  const CurvedFeedCard({
    super.key,
    required this.color,
    required this.child,
    this.onTap,
    this.isFirst = false,
    this.height = 280,
    this.overlap = 40,
    this.contentTopPadding,
    this.backgroundImageUrl,
  });

  final Color color;
  final Widget child;
  final VoidCallback? onTap;
  final bool isFirst;
  final double height;

  /// How much of this card's top lies over the previous card's slot.
  final double overlap;

  double get _heightFactor => (height - overlap) / height;

  /// Space from the card top to its content. Defaults to 92 for the first card
  /// and 80 afterwards (the reference overlap inset); content then adds its own
  /// breathing room where needed.
  final double? contentTopPadding;

  /// Optional cover image (e.g. a video preview GIF) painted behind the
  /// content, with a readability scrim. Falls back to the solid [color].
  final String? backgroundImageUrl;

  @override
  Widget build(BuildContext context) {
    final hasImage =
        backgroundImageUrl != null && backgroundImageUrl!.isNotEmpty;
    final padded = Padding(
      padding: EdgeInsets.only(
        top: contentTopPadding ?? (isFirst ? 92 : overlap + 24),
        left: 32,
      ),
      child: child,
    );
    final card = ClipRRect(
      // Only the bottom-left corner is curved (80dp); all others are square.
      borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(80)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          image: hasImage
              ? DecorationImage(
                  image: NetworkImage(backgroundImageUrl!),
                  fit: BoxFit.cover,
                  onError: (Object _, StackTrace? _) {},
                )
              : null,
        ),
        child: hasImage
            ? Stack(
                children: [
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0, 0.45, 0.55, 1],
                          colors: [
                            Color(0x73000000),
                            Color(0x00000000),
                            Color(0x00000000),
                            Color(0x73000000),
                          ],
                        ),
                      ),
                    ),
                  ),
                  padded,
                ],
              )
            : padded,
      ),
    );

    final tappable = onTap == null
        ? card
        : Material(
            color: Colors.transparent,
            child: InkWell(onTap: onTap, child: card),
          );

    if (isFirst) {
      return SizedBox(height: height, child: tappable);
    }

    return SizedBox(
      height: height - overlap,
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: _heightFactor,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: tappable,
        ),
      ),
    );
  }
}
