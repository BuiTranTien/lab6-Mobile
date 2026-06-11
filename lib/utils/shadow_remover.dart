import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Image processing parameters for the Isolate
class ShadowRemoverParams {
  final Uint8List bytes;
  final String mode; // 'grayscale', 'division', 'subtraction', 'threshold'
  final int dilationRadius; // Grid/block size factor (e.g. 3, 5, 7)
  final int blurRadius; // Gaussian blur radius (e.g. 5, 11, 21)
  final int thresholdValue; // For B&W Threshold mode (e.g. 128)

  ShadowRemoverParams({
    required this.bytes,
    required this.mode,
    required this.dilationRadius,
    required this.blurRadius,
    required this.thresholdValue,
  });

  Map<String, dynamic> toMap() {
    return {
      'bytes': bytes,
      'mode': mode,
      'dilationRadius': dilationRadius,
      'blurRadius': blurRadius,
      'thresholdValue': thresholdValue,
    };
  }

  factory ShadowRemoverParams.fromMap(Map<String, dynamic> map) {
    return ShadowRemoverParams(
      bytes: map['bytes'] as Uint8List,
      mode: map['mode'] as String,
      dilationRadius: map['dilationRadius'] as int,
      blurRadius: map['blurRadius'] as int,
      thresholdValue: map['thresholdValue'] as int,
    );
  }
}

class ShadowRemover {
  /// Entry point for compute isolate
  static Uint8List process(Map<String, dynamic> mapParams) {
    final params = ShadowRemoverParams.fromMap(mapParams);
    
    // 1. Decode original image
    final src = img.decodeImage(params.bytes);
    if (src == null) return params.bytes;

    img.Image processed;

    // 2. Route to appropriate filter
    switch (params.mode) {
      case 'grayscale':
        processed = _convertToGrayscale(src);
        break;
      case 'subtraction':
        processed = _removeShadowSubtraction(src, params.dilationRadius, params.blurRadius);
        break;
      case 'division':
        processed = _removeShadowDivision(src, params.dilationRadius, params.blurRadius);
        break;
      case 'threshold':
        final corrected = _removeShadowDivision(src, params.dilationRadius, params.blurRadius);
        processed = _applyThreshold(corrected, params.thresholdValue);
        break;
      default:
        processed = src;
    }

    // 3. Re-encode as JPEG for performance/sharing
    return Uint8List.fromList(img.encodeJpg(processed, quality: 85));
  }

  /// Convert image to grayscale (Value channel V = max(R,G,B))
  static img.Image _convertToGrayscale(img.Image src) {
    final w = src.width;
    final h = src.height;
    final dst = img.Image(width: w, height: h);

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = src.getPixel(x, y);
        final v = max(p.r, max(p.g, p.b)).toInt();
        dst.setPixelRgb(x, y, v, v, v);
      }
    }
    return dst;
  }

  /// Perform Grayscale Dilation (Maximum in window)
  /// To make this fast, we perform it on a downsampled grid (the 'src' here is already downsampled)
  static img.Image _dilateGrayscale(img.Image src, int radius) {
    final dst = img.Image.from(src);
    final w = src.width;
    final h = src.height;

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        int maxVal = 0;
        for (int ky = -radius; ky <= radius; ky++) {
          for (int kx = -radius; kx <= radius; kx++) {
            final px = (x + kx).clamp(0, w - 1);
            final py = (y + ky).clamp(0, h - 1);
            final val = src.getPixel(px, py).r.toInt();
            if (val > maxVal) {
              maxVal = val;
            }
          }
        }
        dst.setPixelRgb(x, y, maxVal, maxVal, maxVal);
      }
    }
    return dst;
  }

  /// Generate background illumination model using Downsample -> Dilation -> Blur -> Upsample
  static img.Image _estimateBackground(img.Image src, int dilationRad, int blurRad) {
    final w = src.width;
    final h = src.height;

    // 1. Extract V channel (Grayscale representation)
    final vChannel = _convertToGrayscale(src);

    // 2. Downsample V-channel to speed up local spatial operations
    // Target width of 120 pixels provides excellent speed while preserving shadow gradient structure
    const targetW = 120;
    final targetH = (targetW * h / w).round();
    final smallV = img.copyResize(
      vChannel,
      width: targetW,
      height: targetH,
      interpolation: img.Interpolation.bilinear,
    );

    // 3. Apply Grayscale Dilation on downsampled V-channel to erase dark text
    // Dilation radius is mapped down (e.g. radius of 1 or 2 is sufficient for small image)
    final smallDilated = _dilateGrayscale(smallV, max(1, dilationRad ~/ 2));

    // 4. Smooth background illumination estimate with Gaussian blur
    final smallBlurred = img.gaussianBlur(smallDilated, radius: max(1, blurRad ~/ 3));

    // 5. Upsample back to original resolution with bilinear interpolation
    return img.copyResize(
      smallBlurred,
      width: w,
      height: h,
      interpolation: img.Interpolation.bilinear,
    );
  }

  /// Division-based Flat-Field Correction (Normalizes intensity: I_new = I_old / B * 255)
  /// This is color-preserving and yields stunning shadow-removal
  static img.Image _removeShadowDivision(img.Image src, int dilationRad, int blurRad) {
    final w = src.width;
    final h = src.height;
    
    // Estimate background illumination
    final bg = _estimateBackground(src, dilationRad, blurRad);

    final dst = img.Image(width: w, height: h);

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = src.getPixel(x, y);
        final bVal = max(1, bg.getPixel(x, y).r.toInt()); // Background intensity at x, y

        // R' = (R / B) * 255, clamped to [0, 255]
        final r = ((p.r / bVal) * 255).clamp(0, 255).toInt();
        final g = ((p.g / bVal) * 255).clamp(0, 255).toInt();
        final b = ((p.b / bVal) * 255).clamp(0, 255).toInt();

        dst.setPixelRgb(x, y, r, g, b);
      }
    }
    return dst;
  }

  /// Subtraction-based Shadow Removal (Algorithm from PDF: I_new = 255 - (B - I_old))
  static img.Image _removeShadowSubtraction(img.Image src, int dilationRad, int blurRad) {
    final w = src.width;
    final h = src.height;

    // Estimate background illumination
    final bg = _estimateBackground(src, dilationRad, blurRad);

    final dst = img.Image(width: w, height: h);

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = src.getPixel(x, y);
        final bgPixel = bg.getPixel(x, y);

        // Core.absdiff + bitwise_not on V channel in OpenCV Java is: 255 - (B - V)
        // We apply it directly to R, G, B channels
        final r = (255 - (bgPixel.r - p.r).abs()).clamp(0, 255).toInt();
        final g = (255 - (bgPixel.g - p.g).abs()).clamp(0, 255).toInt();
        final b = (255 - (bgPixel.b - p.b).abs()).clamp(0, 255).toInt();

        dst.setPixelRgb(x, y, r, g, b);
      }
    }
    return dst;
  }

  /// Convert corrected document into clean Binary Black and White
  static img.Image _applyThreshold(img.Image src, int threshold) {
    final w = src.width;
    final h = src.height;
    final dst = img.Image(width: w, height: h);

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = src.getPixel(x, y);
        // Calculate intensity
        final intensity = (p.r * 0.299 + p.g * 0.587 + p.b * 0.114).toInt();
        final val = intensity >= threshold ? 255 : 0;
        dst.setPixelRgb(x, y, val, val, val);
      }
    }
    return dst;
  }

  /// Programmatically generates a high-quality test image of a book page with a diagonal shadow
  static Uint8List generateDemoImage() {
    final image = img.Image(width: 800, height: 800);
    
    // Fill background with a warm book-page cream color
    img.fill(image, color: img.ColorRgb8(246, 244, 235));

    // Draw page margin lines (decorative notebook borders)
    // Red vertical margin line
    for (int y = 0; y < 800; y++) {
      image.setPixelRgb(100, y, 230, 150, 150); // Red line
    }

    // Draw horizontal faint blue lines
    for (int y = 120; y < 800; y += 45) {
      for (int x = 101; x < 800; x++) {
        image.setPixelRgb(x, y, 200, 220, 240); // Soft blue notebook line
      }
    }

    // Draw simulated handwriting and book text using built-in font
    _drawText(image, "Mobile App Development - Homework 6", 120, 60, isTitle: true);
    _drawText(image, "Topic: Image Filtering and Shadow Removal", 120, 135);
    _drawText(image, "1. Introduction to Digital Image Processing", 120, 195, isBold: true);
    _drawText(image, "   In document scanning applications, shadows are often cast by", 120, 240);
    _drawText(image, "   the user's hand, device, or uneven background illumination.", 120, 285);
    _drawText(image, "   This app implements shadow removal using flat-field correction.", 120, 330);
    
    _drawText(image, "2. Background Estimation Algorithm", 120, 390, isBold: true);
    _drawText(image, "   First, extract the value/intensity channel of the image.", 120, 435);
    _drawText(image, "   Then, apply grayscale dilation to remove text content.", 120, 480);
    _drawText(image, "   Next, use a strong blur to smooth the illumination profile.", 120, 525);
    _drawText(image, "   Finally, divide the original image by the estimated background.", 120, 570);

    _drawText(image, "3. Implementation Verification", 120, 630, isBold: true);
    _drawText(image, "   Drag the swipe slider in the app to compare before and after.", 120, 675);
    _drawText(image, "   Verify that text in the shadow becomes fully legible and bright.", 120, 720);

    // Apply a harsh diagonal shadow
    // The shadow goes from top-left (darkest) to bottom-right (brightest)
    for (int y = 0; y < 800; y++) {
      for (int x = 0; x < 800; x++) {
        final p = image.getPixel(x, y);
        
        // Calculate distance from shadow source (top-left)
        // Normalize coordinates to [0.0, 1.0]
        final nx = x / 800.0;
        final ny = y / 800.0;
        
        // Shadow factor varies diagonally
        // Across the diagonal line (nx + ny = 1.0) there is a gradient
        final diagonalPos = nx + ny; // 0.0 to 2.0
        
        double shadowFactor;
        if (diagonalPos < 0.8) {
          // Deep shadow region
          shadowFactor = 0.38 + 0.12 * (diagonalPos / 0.8);
        } else if (diagonalPos < 1.3) {
          // Gradient transition edge
          final t = (diagonalPos - 0.8) / (1.3 - 0.8);
          shadowFactor = 0.50 + 0.45 * t;
        } else {
          // Fully illuminated region
          shadowFactor = 0.95 + 0.05 * min(1.0, (diagonalPos - 1.3) / 0.7);
        }

        // Apply a realistic soft-edge penumbra effect (noise to simulate camera sensor)
        final noise = (Random().nextDouble() - 0.5) * 0.015;
        shadowFactor = (shadowFactor + noise).clamp(0.0, 1.0);

        final r = (p.r * shadowFactor).toInt();
        final g = (p.g * shadowFactor).toInt();
        final b = (p.b * shadowFactor).toInt();

        image.setPixelRgb(x, y, r, g, b);
      }
    }

    return Uint8List.fromList(img.encodeJpg(image, quality: 90));
  }

  static void _drawText(img.Image image, String text, int x, int y, {bool isTitle = false, bool isBold = false}) {
    final font = isTitle ? img.arial24 : img.arial14;
    final color = isTitle 
        ? img.ColorRgb8(40, 50, 80) // Dark Slate Blue for title
        : (isBold ? img.ColorRgb8(60, 60, 60) : img.ColorRgb8(90, 90, 90)); // Grey shades

    img.drawString(
      image,
      text,
      font: font,
      x: x,
      y: y,
      color: color,
    );

    // If bold, draw again offset by 1 pixel to simulate bold weight
    if (isBold || isTitle) {
      img.drawString(
        image,
        text,
        font: font,
        x: x + 1,
        y: y,
        color: color,
      );
    }
  }
}
