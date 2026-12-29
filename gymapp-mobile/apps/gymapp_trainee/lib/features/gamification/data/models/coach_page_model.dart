/// What clients say about a coach, as the server gives it (TrainerPublicProfileResponse). Who the
/// coach is comes from `CoachPage`.
class CoachPageModel {
  /// Average stars; null until somebody rated the coach (the server sends 0 for that).
  final double? rating;

  /// How many times this was the coach of the month.
  final int monthsAsBest;

  /// What clients wrote, once the gym approved it.
  final List<String> comments;

  const CoachPageModel({this.rating, this.monthsAsBest = 0, this.comments = const []});

  factory CoachPageModel.fromJson(Map<String, dynamic> json) {
    final rating = (json['displayRating'] as num?)?.toDouble() ?? 0;
    return CoachPageModel(
      rating: rating > 0 ? rating : null,
      monthsAsBest: (json['coachOfTheMonthCount'] as num?)?.toInt() ?? 0,
      comments: [
        for (final item in json['testimonials'] as List? ?? const []) (item as Map)['commentText'].toString(),
      ],
    );
  }
}
