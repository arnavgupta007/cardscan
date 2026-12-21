import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  const size = 1024;
  final canvas = img.Image(width: size, height: size);
  img.fill(canvas, color: img.ColorRgb8(23, 107, 91));
  final ink = img.ColorRgb8(255, 255, 255);
  // A simple card outline and name lines, easy to replace with final branding.
  img.drawRect(
    canvas,
    x1: 170,
    y1: 300,
    x2: 854,
    y2: 755,
    color: ink,
    thickness: 34,
  );
  img.drawRect(
    canvas,
    x1: 430,
    y1: 220,
    x2: 600,
    y2: 330,
    color: ink,
    thickness: 30,
  );
  img.drawCircle(canvas, x: 335, y: 485, radius: 62, color: ink);
  img.drawLine(
    canvas,
    x1: 248,
    y1: 650,
    x2: 420,
    y2: 650,
    color: ink,
    thickness: 32,
  );
  img.drawLine(
    canvas,
    x1: 500,
    y1: 440,
    x2: 770,
    y2: 440,
    color: ink,
    thickness: 30,
  );
  img.drawLine(
    canvas,
    x1: 500,
    y1: 540,
    x2: 770,
    y2: 540,
    color: ink,
    thickness: 30,
  );
  final output = File('assets/icon/cardscan_icon.png');
  output.parent.createSync(recursive: true);
  output.writeAsBytesSync(img.encodePng(canvas));
}
