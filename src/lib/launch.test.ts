import { test } from "node:test";
import assert from "node:assert/strict";
import { LAUNCH_AT, SHOW_AGAIN_MS, countdown, launchPhase, shortCountdown, shouldOpenShow } from "./launch";

const at = Date.parse("2026-12-24T12:00:00+01:00");

test("la data è il 24 dicembre 2026 alle 12 in Italia", () => {
  assert.equal(new Date(LAUNCH_AT).toISOString(), "2026-12-24T11:00:00.000Z");
});

test("prima, durante e dopo", () => {
  assert.equal(launchPhase(at - 1, at), "before");
  assert.equal(launchPhase(at, at), "out");
  assert.equal(launchPhase(at + 15 * 86400_000, at), "over");
});

test("il conto alla rovescia arriva a zero e non va sotto", () => {
  assert.deepEqual(countdown(at - 90061_000, at), { days: 1, hours: 1, minutes: 1, seconds: 1 });
  assert.equal(shortCountdown(at - 90061_000, at), "1g 01:01:01");
  assert.equal(shortCountdown(at - 500, at), "00:00:01");
  assert.equal(shortCountdown(at + 5000, at), "00:00:00");
});

test("l'annuncio compare a ogni apertura, non ricaricando la pagina né dopo l'uscita", () => {
  const now = at - 86400_000;
  assert.equal(shouldOpenShow(now, null, at), true);
  assert.equal(shouldOpenShow(now, now - 1000, at), false);
  assert.equal(shouldOpenShow(now, now - SHOW_AGAIN_MS - 1, at), true);
  assert.equal(shouldOpenShow(at, null, at), false);
});
