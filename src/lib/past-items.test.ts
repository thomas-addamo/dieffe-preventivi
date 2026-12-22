import test from "node:test";
import assert from "node:assert/strict";
import { mergePastItems, similarPastItems, type PastItemRow } from "./past-items";

const row = (id: string, description: string, unitPrice: number, quoteId: string, quoteDate: string): PastItemRow => ({
  id, description, unitPrice, quoteId, quoteDate, unitOfMeasure: "mq", quoteCode: quoteId, clientName: null,
});
const rows = [
  row("1", "Posa **gres** 60x60", 44, "a", "2026-01-10"),
  row("2", "posa gres  60x60", 44, "b", "2026-03-10"),
  row("3", "Posa gres 60x60", 50, "a", "2026-02-10"),
  row("4", "Demolizione tramezzo", 30, "a", "2026-02-10"),
  row("5", " ", 30, "a", "2026-02-10"),
];
const items = mergePastItems(rows, (t) => t.replace(/\*/g, ""));

test("le voci uguali si contano una volta, la più recente davanti", () => {
  assert.deepEqual(items.map((i) => [i.id, i.count]), [["2", 2], ["3", 1], ["4", 1]]);
});

test("le simili: accenti e maiuscole non contano, quella identica non si propone", () => {
  assert.deepEqual(similarPastItems(items, "POSÀ del gres").map((i) => i.id), ["2", "3"]);
  assert.deepEqual(similarPastItems(items, "Demolizione tramezzo"), []);
  assert.deepEqual(similarPastItems(items, "di"), []);
});
