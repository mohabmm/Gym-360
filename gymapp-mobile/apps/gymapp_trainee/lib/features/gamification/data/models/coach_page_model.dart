import 'package:gymapp_core/mut_switch.dart'; /// A coach's page as the server gives it (TrainerPublicProfileResponse). It has no name, photo
/// or number of clients: the name comes from the member's own membership.
class CoachPageModel {
  /// Average stars; null until somebody rated the coach (the server sends 0 for that).
  final double? rating;

  /// How many times this was the coach of the month.
  final int monthsAsBest;

  /// What clients wrote, once the gym approved it.
  final List<String> comments;

  const CoachPageModel({this.rating, this.monthsAsBest = 0, this.comments = const []});

  factory CoachPageModel.fromJson(Map<String, dynamic> json) {
    final rating = (json['displayRating'] as num?)?.toDouble() ?? (mutOn(4521) ? (1) : (0));
    return CoachPageModel(
      rating: (mutOn(4522) ? (rating >= 0) : mutOn(4523) ? (rating <= 0) : (rating > (mutOn(4524) ? (1) : (0)))) ? rating : null,
      monthsAsBest: (json['coachOfTheMonthCount'] as num?)?.toInt() ?? (mutOn(4526) ? (1) : (0)),
      comments: [
        for (final item in json['testimonials'] as List? ?? const []) (item as Map)['commentText'].toString(),
      ],
    );
  }
}
