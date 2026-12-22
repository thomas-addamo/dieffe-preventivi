// Test della scelta della guida dell'assistente: `pnpm test`.
import { test } from "node:test";
import assert from "node:assert/strict";
import { guideFor, helpPlatform } from "./help-platform";

test("riconosce l'app da cui arriva la domanda", () => {
  assert.equal(helpPlatform("DieffeMac/5.0.0 (nativa)"), "mac");
  assert.equal(helpPlatform("DieffeiOS/4.16.0 (nativa)"), "iphone");
  // L'app desktop attuale mostra il sito: vale la guida del sito.
  assert.equal(helpPlatform("Mozilla/5.0 (Macintosh) Chrome/140 DieffeDesktop/4.6.0"), "web");
  assert.equal(helpPlatform(null), "web");
});

test("mette per prima la guida giusta", () => {
  assert.match(guideFor("mac").text, /^DIEFFE PER MAC/);
  assert.match(guideFor("iphone").text, /^DIEFFE PER IPHONE/);
  assert.match(guideFor("web").text, /^DIEFFE PREVENTIVI/);
});
