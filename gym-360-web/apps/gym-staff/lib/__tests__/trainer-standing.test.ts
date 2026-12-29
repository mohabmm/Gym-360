import { test, expect } from '@playwright/test';
import { FEATURE_FLAG_KEYS as K } from '../../../../packages/@gym360/ui/src/lib/feature-flags/keys';
import { trainerStanding } from '../trainer-standing';
import { trainerWords } from '../trainers-text';

// Every coach stood at "Rating 0" and "Score 0" in gyms where nobody can rate them.
const EN = trainerWords.en;
const coach = { rating: 0, monthlyScore: 0 };

test('no rating and no score where the gym uses neither', () => {
  expect(trainerStanding(coach, () => false, EN)).toEqual({ rating: null, score: null });
});

test('each shows with its own feature', () => {
  expect(trainerStanding({ rating: 4.5, monthlyScore: 80 }, (k) => k === K.PT_COACH_RATINGS, EN)).toEqual({ rating: '4.5/5', score: null });
  expect(trainerStanding({ rating: 4.5, monthlyScore: 80 }, (k) => k === K.COACH_LEADERBOARD, EN)).toEqual({ rating: null, score: '80' });
});

test('a coach nobody rated yet is not a coach rated 0', () => {
  expect(trainerStanding(coach, () => true, EN).rating).toBe('None yet');
  expect(trainerStanding(coach, () => true, trainerWords.ar).rating).toBe('لسه مفيش');
});
