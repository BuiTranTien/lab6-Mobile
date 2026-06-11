import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lab06_mobile/utils/shadow_remover.dart';

void main() {
  group('ShadowRemover Unit Tests', () {
    test('generateDemoImage returns non-empty JPEG bytes', () {
      final bytes = ShadowRemover.generateDemoImage();
      expect(bytes, isNotEmpty);

      // Verify it's a valid JPEG image by decoding it
      final image = img.decodeImage(bytes);
      expect(image, isNotNull);
      expect(image!.width, equals(800));
      expect(image.height, equals(800));
    });

    test('process image - grayscale mode', () {
      final originalBytes = ShadowRemover.generateDemoImage();
      
      final params = ShadowRemoverParams(
        bytes: originalBytes,
        mode: 'grayscale',
        dilationRadius: 3,
        blurRadius: 11,
        thresholdValue: 128,
      );

      final resultBytes = ShadowRemover.process(params.toMap());
      expect(resultBytes, isNotEmpty);

      final resultImage = img.decodeImage(resultBytes);
      expect(resultImage, isNotNull);
      
      // Grayscale images should have identical R, G, B channels
      final p = resultImage!.getPixel(100, 100);
      expect(p.r.toInt(), equals(p.g.toInt()));
      expect(p.g.toInt(), equals(p.b.toInt()));
    });

    test('process image - division mode', () {
      final originalBytes = ShadowRemover.generateDemoImage();
      
      final params = ShadowRemoverParams(
        bytes: originalBytes,
        mode: 'division',
        dilationRadius: 3,
        blurRadius: 11,
        thresholdValue: 128,
      );

      final resultBytes = ShadowRemover.process(params.toMap());
      expect(resultBytes, isNotEmpty);

      final resultImage = img.decodeImage(resultBytes);
      expect(resultImage, isNotNull);
    });

    test('process image - threshold binary mode', () {
      final originalBytes = ShadowRemover.generateDemoImage();
      
      final params = ShadowRemoverParams(
        bytes: originalBytes,
        mode: 'threshold',
        dilationRadius: 3,
        blurRadius: 11,
        thresholdValue: 128,
      );

      final resultBytes = ShadowRemover.process(params.toMap());
      expect(resultBytes, isNotEmpty);

      final resultImage = img.decodeImage(resultBytes);
      expect(resultImage, isNotNull);

      // Pixels should be either black (0) or white (255)
      final p = resultImage!.getPixel(200, 200);
      final val = p.r.toInt();
      expect(val == 0 || val == 255, isTrue);
    });
  });
}
