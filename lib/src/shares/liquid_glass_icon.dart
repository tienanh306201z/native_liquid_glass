import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The source type of a [NativeLiquidGlassIcon].
enum _IconSourceType { sfSymbol, iconData, asset }

/// A unified icon representation for all Liquid Glass widgets.
///
/// Supports three icon sources:
/// - **SF Symbol** — native iOS system icons, referenced by name.
/// - **IconData** — Flutter Material/Cupertino icon glyphs.
/// - **Asset** — image assets from the app bundle (PNG, SVG, etc.).
///
/// On iOS, [sfSymbol] is preferred and rendered natively. [iconData] and
/// [asset] icons are rasterized to PNG and sent over the platform channel.
///
/// On non-iOS platforms, the [fallbackIcon] getter returns a Flutter [Widget].
///
/// ```dart
/// // SF Symbol (preferred on iOS)
/// NativeLiquidGlassIcon.sfSymbol('star.fill')
///
/// // Flutter IconData
/// NativeLiquidGlassIcon.iconData(Icons.star)
///
/// // Asset image
/// NativeLiquidGlassIcon.asset('assets/icons/star.png')
/// ```
@immutable
class NativeLiquidGlassIcon {
  final _IconSourceType _type;

  /// SF Symbol name. Non-null only when constructed via [NativeLiquidGlassIcon.sfSymbol].
  final String? sfSymbolName;

  /// Flutter icon data. Non-null only when constructed via [NativeLiquidGlassIcon.iconData].
  final IconData? iconDataValue;

  /// Asset path. Non-null only when constructed via [NativeLiquidGlassIcon.asset].
  final String? assetPath;

  /// Creates an icon from an SF Symbol name (native iOS).
  const NativeLiquidGlassIcon.sfSymbol(String name)
    : _type = _IconSourceType.sfSymbol,
      sfSymbolName = name,
      iconDataValue = null,
      assetPath = null;

  /// Creates an icon from Flutter [IconData].
  const NativeLiquidGlassIcon.iconData(IconData data)
    : _type = _IconSourceType.iconData,
      sfSymbolName = null,
      iconDataValue = data,
      assetPath = null;

  /// Creates an icon from an asset path (PNG, SVG, etc.).
  const NativeLiquidGlassIcon.asset(String path)
    : _type = _IconSourceType.asset,
      sfSymbolName = null,
      iconDataValue = null,
      assetPath = path;

  /// Whether this icon is an SF Symbol.
  bool get isSfSymbol => _type == _IconSourceType.sfSymbol;

  /// Whether this icon is Flutter [IconData].
  bool get isIconData => _type == _IconSourceType.iconData;

  /// Whether this icon is an asset image.
  bool get isAsset => _type == _IconSourceType.asset;

  /// Returns a Flutter [Widget] for non-iOS fallback rendering.
  ///
  /// [size] and [color] are optional overrides.
  Widget fallbackIcon({double? size, Color? color}) {
    switch (_type) {
      case _IconSourceType.sfSymbol:
        // SF Symbols don't render off iOS 26+; draw a neutral outlined circle
        // with the ambient IconTheme so the slot keeps its size.
        return Builder(
          builder: (context) {
            final iconTheme = IconTheme.of(context);
            final side = size ?? iconTheme.size ?? 24.0;
            final stroke = color ?? iconTheme.color ?? const Color(0xFF000000);
            return SizedBox.square(
              dimension: side,
              child: Center(
                child: Container(
                  width: side * 20 / 24,
                  height: side * 20 / 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: stroke, width: side / 12),
                  ),
                ),
              ),
            );
          },
        );
      case _IconSourceType.iconData:
        return Icon(iconDataValue, size: size, color: color);
      case _IconSourceType.asset:
        final path = assetPath!;
        if (path.toLowerCase().endsWith('.svg')) {
          return SvgPicture.asset(
            path,
            width: size,
            height: size,
            colorFilter: color != null ? ColorFilter.mode(color, BlendMode.srcIn) : null,
          );
        }
        return ImageIcon(AssetImage(path), size: size, color: color);
    }
  }

  /// Serializes this icon for the native platform channel creation params.
  ///
  /// Returns a map with keys the native side expects:
  /// - `'sfSymbolName'` — SF Symbol string (or null).
  /// - `'iconDataPng'` — rasterized PNG bytes from IconData (or null).
  /// - `'assetIconPng'` — image bytes of an asset (or null).
  ///
  /// Call [resolveIconPayload] first to populate the image bytes.
  Map<String, Object?> toNativeMap(NativeLiquidGlassIconPayload? payload) {
    return <String, Object?>{
      'sfSymbolName': sfSymbolName,
      'iconDataPng': payload?.iconDataPng,
      'assetIconPng': payload?.assetIconPng,
    };
  }

  /// A synchronous hash for change detection / native view signature.
  int get nativeSignature {
    switch (_type) {
      case _IconSourceType.sfSymbol:
        return Object.hash('sf', sfSymbolName);
      case _IconSourceType.iconData:
        return Object.hash('id', iconDataValue?.codePoint, iconDataValue?.fontFamily, iconDataValue?.fontPackage);
      case _IconSourceType.asset:
        return Object.hash('asset', assetPath);
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NativeLiquidGlassIcon &&
        other._type == _type &&
        other.sfSymbolName == sfSymbolName &&
        other.iconDataValue == iconDataValue &&
        other.assetPath == assetPath;
  }

  @override
  int get hashCode => nativeSignature;
}

/// Pre-resolved binary payloads for sending a [NativeLiquidGlassIcon] to iOS.
class NativeLiquidGlassIconPayload {
  /// Rasterized PNG bytes for an [IconData] icon.
  final Uint8List? iconDataPng;

  /// Image bytes for an asset icon. SVG assets are rasterized to PNG.
  final Uint8List? assetIconPng;

  const NativeLiquidGlassIconPayload({this.iconDataPng, this.assetIconPng});

  /// Whether the payload has been resolved (may still be null if the icon
  /// was an SF Symbol which needs no payload).
  bool get isEmpty => iconDataPng == null && assetIconPng == null;
}

// ---------------------------------------------------------------------------
// Payload resolution
// ---------------------------------------------------------------------------

/// Icons are rasterized once at this logical size; the native side scales them.
const double _iconCanvasSize = 64;

const NativeLiquidGlassIconPayload _emptyPayload = NativeLiquidGlassIconPayload();

final Map<Object, NativeLiquidGlassIconPayload> _payloads = {};

/// Resolutions in flight, so widgets that request the same icon at the same time
/// share one rasterization.
final Map<Object, Future<NativeLiquidGlassIconPayload>> _pendingPayloads = {};

/// Clears all internal icon payload caches.
void clearNativeLiquidGlassIconCaches() {
  _payloads.clear();
  _pendingPayloads.clear();
}

/// Returns the payload for [icon] if it is available without waiting: always for
/// SF Symbols, and for other icons once they have been resolved before.
///
/// Lets a widget build its native view in the first frame instead of showing a
/// placeholder.
NativeLiquidGlassIconPayload? resolvedIconPayload(NativeLiquidGlassIcon? icon) {
  if (icon == null || icon.isSfSymbol) return _emptyPayload;
  return _payloads[_payloadKey(icon)];
}

/// Resolves the native binary payload for [icon].
///
/// For SF Symbols this returns an empty payload. [IconData] and SVG assets are
/// rasterized, other assets are loaded; both are cached.
Future<NativeLiquidGlassIconPayload> resolveIconPayload(NativeLiquidGlassIcon? icon) async {
  final resolved = resolvedIconPayload(icon);
  if (resolved != null) return resolved;

  final key = _payloadKey(icon!);
  return _pendingPayloads[key] ??= _loadPayload(icon).then((payload) {
    _pendingPayloads.remove(key);
    return _payloads[key] = payload;
  });
}

Object _payloadKey(NativeLiquidGlassIcon icon) => (icon, _devicePixelRatio);

Future<NativeLiquidGlassIconPayload> _loadPayload(NativeLiquidGlassIcon icon) async {
  // An icon that cannot be loaded leaves its slot empty rather than taking the
  // whole bar down with it.
  try {
    if (icon.isIconData) return NativeLiquidGlassIconPayload(iconDataPng: await _rasterizeGlyph(icon.iconDataValue!));
    return NativeLiquidGlassIconPayload(assetIconPng: await _loadAsset(icon.assetPath!));
  } catch (error) {
    assert(() {
      debugPrint('native_liquid_glass: could not load icon ${icon.assetPath ?? icon.iconDataValue}: $error');
      return true;
    }());
    return _emptyPayload;
  }
}

Future<Uint8List> _loadAsset(String path) async {
  final data = await rootBundle.load(path);
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  return path.toLowerCase().endsWith('.svg') ? _rasterizeSvg(bytes) : bytes;
}

Future<Uint8List> _rasterizeSvg(Uint8List bytes) async {
  final info = await vg.loadPicture(SvgBytesLoader(bytes), null);
  try {
    final scale = _iconCanvasSize / info.size.longestSide;
    return await _encodePng(info.size * scale, (canvas) {
      canvas.scale(scale);
      canvas.drawPicture(info.picture);
    });
  } finally {
    info.picture.dispose();
  }
}

Future<Uint8List> _rasterizeGlyph(IconData icon) {
  // The glyph is drawn smaller than the canvas because some fonts paint outside
  // their em box; the native side trims the padding.
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        inherit: false,
        color: const Color(0xFFFFFFFF),
        fontSize: 34,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
      ),
    ),
  )..layout();
  const size = Size.square(_iconCanvasSize);
  return _encodePng(size, (canvas) {
    painter.paint(canvas, Offset((size.width - painter.width) / 2, (size.height - painter.height) / 2));
    painter.dispose();
  });
}

Future<Uint8List> _encodePng(Size size, void Function(Canvas canvas) paint) async {
  final ratio = _devicePixelRatio;
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder)..scale(ratio));
  final picture = recorder.endRecording();
  final image = await picture.toImage((size.width * ratio).ceil(), (size.height * ratio).ceil());
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

double get _devicePixelRatio {
  final views = ui.PlatformDispatcher.instance.views;
  return views.isEmpty ? 3 : views.first.devicePixelRatio;
}
