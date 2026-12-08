import { test } from "node:test";
import assert from "node:assert/strict";
import { dueItems, isQuiet, needsWake, parseDevice } from "./device.ts";

const now = new Date("2026-12-08T18:00:00Z");
const base = {
  deviceToken: "ab".repeat(32),
  environment: "production",
  timeZone: "America/New_York",
  paused: false,
  quietStart: 22,
  quietEnd: 7,
  items: [
    { id: "interrupt-a", fireAt: "2026-12-08T17:50:00Z", title: "Interrupt", body: "What am I avoiding?" },
    { id: "old", fireAt: "2026-12-08T10:00:00Z", title: "Koe", body: "Stale" },
    { id: "later", fireAt: "2026-12-08T23:00:00Z", title: "Koe", body: "Later" },
  ],
};

test("parses a sync body and rejects a bad token", () => {
  assert.equal(parseDevice({ ...base, deviceToken: "nope" }, now), undefined);
  const device = parseDevice(base, now);
  assert.equal(device?.items.length, 3);
});

test("only recent due items are sent", () => {
  const device = parseDevice(base, now)!;
  assert.deepEqual(dueItems(device, now).map((item) => item.id), ["interrupt-a"]);
  assert.deepEqual(dueItems({ ...device, paused: true }, now), []);
});

test("quiet hours follow the device's time zone", () => {
  const device = parseDevice(base, now)!;
  assert.equal(isQuiet(new Date("2026-12-09T04:00:00Z"), device), true); // 11 PM in New York
  assert.equal(isQuiet(now, device), false); // 1 PM
  assert.equal(needsWake(device, now), true);
  assert.equal(needsWake({ ...device, lastWake: "2026-12-08T17:00:00Z" }, now), false);
});

test("a development build pushes through the APNs sandbox", () => {
  const device = parseDevice({ ...base, environment: "development" }, now)!;
  assert.equal(device.environment, "sandbox");
});

test("late messages wait out quiet hours", () => {
  const device = parseDevice(base, now)!;
  // 18:00Z is 13:00 in New York.
  assert.equal(dueItems({ ...device, quietStart: 12, quietEnd: 14 }, now).length, 0);
  assert.equal(dueItems(device, now).length, 1);
});
