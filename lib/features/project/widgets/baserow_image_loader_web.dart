// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/baserow_media.dart';
import '../../../core/constants.dart';

bool _isBaserowMediaHost(String url) {
  final u = Uri.tryParse(url);
  if (u == null || u.host.isEmpty) return false;
  final expected = Uri.parse(AppConstants.baserowBaseUrl).host.toLowerCase();
  return u.host.toLowerCase() == expected;
}

String _cssObjectFit(BoxFit fit) {
  switch (fit) {
    case BoxFit.contain:
      return 'contain';
    case BoxFit.cover:
      return 'cover';
    case BoxFit.fill:
      return 'fill';
    case BoxFit.fitWidth:
    case BoxFit.fitHeight:
      return 'scale-down';
    default:
      return 'contain';
  }
}

/// On Flutter Web, [CachedNetworkImage] uses `fetch` with custom headers, which
/// triggers a strict CORS check. Baserow/nginx often emits
/// `Access-Control-Allow-Origin: https://iie.inman-electric.com` only, which
/// blocks `http://localhost:*`.  A plain `<img src>` (no `crossorigin`) loads
/// for display the same way normal cross-site images do, avoiding that failure
/// mode during local dev. Thumbnails/full file URLs from Baserow are typically
/// unguessable paths and are loaded without the API token (same as opening the
/// URL in a new tab).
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
  if (!_isBaserowMediaHost(resolvedUrl)) {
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

  return _BaserowHtmlImg(
    url: resolvedUrl,
    width: width,
    height: height,
    objectFit: _cssObjectFit(fit),
    borderRadius: borderRadius,
    errorWidget: errorWidget,
  );
}

class _BaserowHtmlImg extends StatefulWidget {
  const _BaserowHtmlImg({
    required this.url,
    required this.width,
    required this.height,
    required this.objectFit,
    required this.borderRadius,
    this.errorWidget,
  });

  final String url;
  final double? width;
  final double? height;
  final String objectFit;
  final double borderRadius;
  final LoadingErrorWidgetBuilder? errorWidget;

  @override
  State<_BaserowHtmlImg> createState() => _BaserowHtmlImgState();
}

class _BaserowHtmlImgState extends State<_BaserowHtmlImg> {
  late final String _viewType;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _viewType =
        'baserow-html-img-${identityHashCode(this)}-${widget.url.hashCode}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final img = html.ImageElement()
        ..src = widget.url
        ..alt = ''
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = widget.objectFit
        ..style.display = 'block';

      if (widget.borderRadius > 0) {
        final r = widget.borderRadius;
        img.style.borderRadius = '${r}px';
      }

      img.onError.listen((_) {
        if (mounted) {
          setState(() => _error = Object());
        }
      });

      return img;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && widget.errorWidget != null) {
      return widget.errorWidget!(context, widget.url, _error!);
    }

    final view = HtmlElementView(viewType: _viewType);
    if (widget.width != null || widget.height != null) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: view,
      );
    }
    return view;
  }
}
