import 'dart:io';
import 'package:image/image.dart' as img;
import 'dart:math';

void main() {
  // Read the original image
  final imageBytes = File('assets/app_logo.png').readAsBytesSync();
  final originalImage = img.decodeImage(imageBytes);

  if (originalImage == null) {
    print('Failed to decode image');
    return;
  }

  final width = originalImage.width;
  final height = originalImage.height;
  final radius = min(width, height) / 2.0;
  final centerX = width / 2.0;
  final centerY = height / 2.0;

  // Create a new image with a transparent background
  final circularImage = img.Image(width: width, height: height, numChannels: 4);
  img.fill(circularImage, color: img.ColorRgba8(0, 0, 0, 0));

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final dx = x - centerX;
      final dy = y - centerY;
      final distance = sqrt(dx * dx + dy * dy);

      if (distance <= radius) {
        // Anti-aliasing for the edge
        final alpha = (radius - distance).clamp(0.0, 1.0);
        final pixel = originalImage.getPixel(x, y);
        
        if (alpha == 1.0) {
          circularImage.setPixel(x, y, pixel);
        } else {
          // Blend with transparency
          final r = pixel.r;
          final g = pixel.g;
          final b = pixel.b;
          final originalA = pixel.a;
          final newA = (originalA * alpha).toInt();
          circularImage.setPixelRgba(x, y, r, g, b, newA);
        }
      }
    }
  }

  // Save the cropped circular image back
  File('assets/app_logo_circular.png').writeAsBytesSync(img.encodePng(circularImage));
  
  // Replace the original for flutter_launcher_icons
  File('assets/app_logo.png').writeAsBytesSync(img.encodePng(circularImage));
  print('Successfully cropped to circle and saved!');
}
