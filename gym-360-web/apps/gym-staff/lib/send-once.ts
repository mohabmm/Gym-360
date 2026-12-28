/**
 * The number a payment is sent with. Pressing Save again after "no connection" sends the same
 * number, so the server knows it already has this payment. Another payment (another sum or member,
 * or the same one after it went through) gets a new number.
 */
export function paymentNumbers(newNumber: () => string = () => crypto.randomUUID()) {
  let waiting: { payment: string; number: string } | null = null;
  return {
    numberFor(payment: object) {
      const text = JSON.stringify(payment);
      if (waiting?.payment !== text) waiting = { payment: text, number: newNumber() };
      return waiting.number;
    },
    recorded() {
      waiting = null;
    },
  };
}
