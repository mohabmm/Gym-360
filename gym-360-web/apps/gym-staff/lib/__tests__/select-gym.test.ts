import { expect, test } from '@playwright/test';
import { refusalText } from '../select-gym';

test('an owner refused a gym reads why, not the raw answer of the server', () => {
  const answer = '{"data":null,"errors":[{"code":"AUTH.FORBIDDEN","message":"You do not own this gym.","meta":null}],"meta":null}';
  expect([refusalText(answer), refusalText(''), refusalText('<html>502</html>'), refusalText('{"errors":[]}')]).toEqual([
    'You do not own this gym.', ...Array(3).fill('This gym could not be opened. Try again in a moment.'),
  ]);
});
