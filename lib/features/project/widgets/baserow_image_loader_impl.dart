import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/baserow_media.dart';

/// Non-web and tests: decode images via [CachedNetworkImage] (sends auth headers).
Widget baserowDecodedImage({
  required String resolvedUrl,
  String? authorizationHeader,
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  double borderRadius = 0,
  PlaceholderWidgetBuilder? placeholder,
  LoadingErrorWidgetBuilder? errorWidget,
}) {
  final radius = BorderRadius.circular(borderRadius);
  Widget child = CachedNetworkImage(
    imageUrl: resolvedUrl,
    httpHeaders: baserowFileAuthHeaders(
      resolvedUrl: resolvedUrl,
      authorizationHeader: authorizationHeader,
    ),
    width: width,
    height: height,
    fit: fit,
    placeholder: placeholder,
    errorWidget: errorWidget,
  );
  if (borderRadius > 0) {
    child = ClipRRect(borderRadius: radius, child: child);
  }
  return child;
}
