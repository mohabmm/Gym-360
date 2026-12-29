/// What the calorie calculator takes, as the server checks it (CalorieCalculator): outside it a number
/// is a slip of the finger (a height of 17), and the coach is told in which box.
enum BodyLimit {
  age(16, 80),
  height(130, 220),
  weight(35, 250);

  final num min;
  final num max;

  const BodyLimit(this.min, this.max);

  bool takes(num value) => value >= min && value <= max;
}
