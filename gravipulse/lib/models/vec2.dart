import 'dart:math' as math;

/// Vector 2D inmutable para calculos de fisica en coordenadas normalizadas.
class Vec2 {
  const Vec2(this.x, this.y);

  static const Vec2 zero = Vec2(0, 0);

  final double x;
  final double y;

  double get lengthSquared => x * x + y * y;
  double get length => math.sqrt(lengthSquared);

  Vec2 get normalized {
    final double len = length;
    if (len < 1e-8) return Vec2.zero;
    return Vec2(x / len, y / len);
  }

  Vec2 operator +(Vec2 other) => Vec2(x + other.x, y + other.y);
  Vec2 operator -(Vec2 other) => Vec2(x - other.x, y - other.y);
  Vec2 operator *(double scalar) => Vec2(x * scalar, y * scalar);
  Vec2 operator /(double scalar) => Vec2(x / scalar, y / scalar);
  Vec2 operator -() => Vec2(-x, -y);

  double dot(Vec2 other) => x * other.x + y * other.y;

  double distanceTo(Vec2 other) => (this - other).length;

  Vec2 clampMagnitude(double maxLength) {
    final double lenSq = lengthSquared;
    if (lenSq <= maxLength * maxLength) return this;
    final double scale = maxLength / math.sqrt(lenSq);
    return Vec2(x * scale, y * scale);
  }

  static Vec2 lerp(Vec2 a, Vec2 b, double t) {
    return Vec2(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
  }

  @override
  bool operator ==(Object other) =>
      other is Vec2 && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vec2(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)})';
}
