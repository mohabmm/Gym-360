import { FEATURE_FLAG_KEYS as K } from '../../../packages/@gym360/ui/src/lib/feature-flags/keys';
import type { TrainerText } from './trainers-text';

interface Standing {
  rating: number;
  monthlyScore: number;
}

/**
 * A coach's rating and monthly score, in words, as this gym uses them: null where its members do not
 * rate coaches or it keeps no score. A coach nobody rated yet has no rating, not a 0.
 */
export function trainerStanding({ rating, monthlyScore }: Standing, isEnabled: (key: string) => boolean, t: Pick<TrainerText, 'noRatingYet'>) {
  return {
    rating: isEnabled(K.PT_COACH_RATINGS) ? ratingText(rating, t.noRatingYet) : null,
    score: isEnabled(K.COACH_LEADERBOARD) ? monthlyScore.toString() : null,
  };
}

const ratingText = (rating: number, none: string) => (rating > 0 ? `${rating}/5` : none);
