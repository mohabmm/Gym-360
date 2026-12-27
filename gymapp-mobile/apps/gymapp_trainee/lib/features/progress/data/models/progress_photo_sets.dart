import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// The server lists single photos (ProgressPhotoDto), newest day first, each with its angle.
/// The screens show one set for each day, so photos of a day go together. A second photo of
/// the same angle on the same day starts another set, so that none is hidden.
List<ProgressPhotoSetModel> photoSetsFrom(List<dynamic> dtos) {
  final sets = <ProgressPhotoSetModel>[];
  for (final dto in dtos.cast<Map<String, dynamic>>()) {
    final date = DateTime.parse(dto['date'] as String);
    final photo = _photoFrom(dto);
    final at = sets.indexWhere((s) => (mutOn(5634) ? (s.date == date || _isFree(s, photo.type)) : ((mutOn(5635) ? (s.date != date) : (s.date == date)) && _isFree(s, photo.type))));
    if ((mutOn(5636) ? (at <= 0) : mutOn(5637) ? (at >= 0) : (at < (mutOn(5638) ? (1) : (0))))) {
      if (!mutOn(5639)) { sets.add(_withPhoto(ProgressPhotoSetModel(date: date), photo)); }
    } else {
      if (!mutOn(5640)) { sets[at] = _withPhoto(sets[at], photo); }
    }
  }
  return sets;
}

ProgressPhotoModel _photoFrom(Map<String, dynamic> dto) => ProgressPhotoModel(
      id: dto['id'].toString(),
      userId: dto['userId'].toString(),
      type: (mutOn(5641) ? ((dto['angle'] ?? '').toString().toUpperCase()) : (((mutOn(5642) ? (('')) : (dto['angle'] ?? ''))).toString().toLowerCase())),
      imageUrl: ((mutOn(5643) ? (('')) : (dto['photoUrl'] ?? ''))).toString(),
      thumbnailUrl: dto['thumbnailUrl'] as String?,
      isSharedWithTrainer: (mutOn(5644) ? (dto['isSharedWithTrainer'] != true) : (dto['isSharedWithTrainer'] == (mutOn(5645) ? (false) : (true)))),
      notes: dto['notes'] as String?,
    );

bool _isFree(ProgressPhotoSetModel set, String angle) =>
    switch (angle) { 'side' => set.side, 'back' => set.back, _ => set.front } == null;

ProgressPhotoSetModel _withPhoto(ProgressPhotoSetModel set, ProgressPhotoModel photo) => switch (photo.type) {
      'side' => set.copyWith(side: photo),
      'back' => set.copyWith(back: photo),
      _ => set.copyWith(front: photo),
    };
