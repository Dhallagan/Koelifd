import { createHash } from "node:crypto";

/** What the phone sends (`KoeCloudSnapshot` in the app). Already worded; no journal text. */
export interface Item {
  id: string;
  fireAt: string; // ISO 8601
  title: string;
  body: string;
}

export interface Device {
  deviceToken: string;
  environment: "sandbox" | "production";
  timeZone: string;
  paused: boolean;
  quietStart: number;
  quietEnd: number;
  items: Item[];
  updatedAt: string;
  lastWake?: string;
}

const MAX_ITEMS = 40;
const MAX_TEXT = 300;

function text(value: unknown, max: number): string {
  return typeof value === "string" ? value.trim().slice(0, max) : "";
}

function hour(value: unknown, fallback: number): number {
  return typeof value === "number" && Number.isInteger(value) && value >= 0 && value <= 23 ? value : fallback;
}

/** Validates a sync body. Returns undefined when it isn't usable. */
export function parseDevice(body: unknown, now: Date): Device | undefined {
  if (typeof body !== "object" || body === null) return undefined;
  const raw = body as Record<string, unknown>;
  const deviceToken = text(raw.deviceToken, 200);
  if (!/^[0-9a-f]{32,200}$/i.test(deviceToken)) return undefined;
  const timeZone = text(raw.timeZone, 64) || "UTC";
  try {
    new Intl.DateTimeFormat("en-US", { timeZone });
  } catch {
    return undefined;
  }
  const items = (Array.isArray(raw.items) ? raw.items : [])
    .slice(0, MAX_ITEMS)
    .map((item): Item | undefined => {
      if (typeof item !== "object" || item === null) return undefined;
      const value = item as Record<string, unknown>;
      const fireAt = new Date(text(value.fireAt, 40));
      const id = text(value.id, 120);
      const bodyText = text(value.body, MAX_TEXT);
      if (!id || !bodyText || Number.isNaN(fireAt.getTime())) return undefined;
      return { id, fireAt: fireAt.toISOString(), title: text(value.title, 40) || "Koe", body: bodyText };
    })
    .filter((item): item is Item => item !== undefined);
  return {
    deviceToken,
    environment: raw.environment === "sandbox" || raw.environment === "development" ? "sandbox" : "production",
    timeZone,
    paused: raw.paused === true,
    quietStart: hour(raw.quietStart, 22),
    quietEnd: hour(raw.quietEnd, 7),
    items,
    updatedAt: now.toISOString(),
  };
}

export function deviceId(token: string): string {
  return createHash("sha256").update(token).digest("hex").slice(0, 32);
}

/** The local hour in the device's time zone. */
export function localHour(date: Date, timeZone: string): number {
  const text = new Intl.DateTimeFormat("en-US", { timeZone, hour: "numeric", hourCycle: "h23" }).format(date);
  return Number.parseInt(text, 10) % 24;
}

export function isQuiet(date: Date, device: Device): boolean {
  const hourNow = localHour(date, device.timeZone);
  const { quietStart: start, quietEnd: end } = device;
  if (start === end) return false;
  return start < end ? hourNow >= start && hourNow < end : hourNow >= start || hourNow < end;
}

/** Messages whose time has come (and not more than two hours ago: stale ones are dropped). */
export function dueItems(device: Device, now: Date, windowMs = 2 * 3600_000): Item[] {
  // A message running late must not land in quiet hours with a sound.
  if (device.paused || isQuiet(now, device)) return [];
  return device.items.filter((item) => {
    const at = new Date(item.fireAt).getTime();
    return at <= now.getTime() && at > now.getTime() - windowMs;
  });
}

/** A silent wake every 3 hours in waking hours, so the phone runs Koe's heartbeat. */
export function needsWake(device: Device, now: Date, everyMs = 3 * 3600_000): boolean {
  if (device.paused || isQuiet(now, device)) return false;
  const last = device.lastWake ? new Date(device.lastWake).getTime() : 0;
  return now.getTime() - last >= everyMs;
}
