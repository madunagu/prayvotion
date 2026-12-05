import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Renders raster or SVG network images with a semantic fallback.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    required this.fallbackIcon,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final String url;
  final IconData fallbackIcon;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Center(child: Icon(fallbackIcon)),
    );

    if (url.toLowerCase().endsWith('.svg')) {
      return SvgPicture.network(
        url,
        fit: fit,
        width: width,
        height: height,
        placeholderBuilder: (_) => placeholder,
      );
    }

    return Image.network(
      url,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (context, error, stack) => placeholder,
    );
  }
}
