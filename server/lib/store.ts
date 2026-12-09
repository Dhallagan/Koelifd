import { Redis } from "@upstash/redis";
import type { Device } from "./device.js";

/**
 * Durable state in Upstash Redis (add it from the Vercel Marketplace; it sets
 * KV_REST_API_URL and KV_REST_API_TOKEN, or UPSTASH_REDIS_REST_URL and UPSTASH_REDIS_REST_TOKEN).
 */
let redis: Redis | undefined;

function db(): Redis {
  if (redis) return redis;
  const url = process.env.KV_REST_API_URL ?? process.env.UPSTASH_REDIS_REST_URL;
  const token = process.env.KV_REST_API_TOKEN ?? process.env.UPSTASH_REDIS_REST_TOKEN;
  if (!url || !token) throw new Error("Redis is not configured");
  redis = new Redis({ url, token });
  return redis;
}

const DEVICES = "koe:devices";
const deviceKey = (id: string) => `koe:device:${id}`;
const wakeKey = (id: string) => `koe:wake:${id}`;
const sentKey = (id: string, item: string) => `koe:sent:${id}:${item}`;
/** A device that hasn't synced in 30 days is forgotten. */
const DEVICE_TTL = 30 * 86400;

export async function saveDevice(id: string, device: Device): Promise<void> {
  await db().set(deviceKey(id), device, { ex: DEVICE_TTL });
  await db().sadd(DEVICES, id);
}

export async function loadDevice(id: string): Promise<Device | null> {
  const [device, lastWake] = await Promise.all([db().get<Device>(deviceKey(id)), db().get<string>(wakeKey(id))]);
  if (!device) return null;
  return lastWake ? { ...device, lastWake } : device;
}

export async function deviceIds(): Promise<string[]> {
  return db().smembers(DEVICES);
}

export async function forgetDevice(id: string): Promise<void> {
  await db().del(deviceKey(id), wakeKey(id));
  await db().srem(DEVICES, id);
}

/** Claims an item for sending. Only the first caller gets true, so a repeated run never double-sends. */
export async function claim(id: string, item: string): Promise<boolean> {
  const result = await db().set(sentKey(id, item), 1, { nx: true, ex: 3 * 86400 });
  return result === "OK";
}

/** Gives an item back after a failed send, so the next heartbeat retries it. */
export async function release(id: string, item: string): Promise<void> {
  await db().del(sentKey(id, item));
}

/**
 * Records a silent wake under its own key, so it never overwrites a snapshot the phone
 * synced while the push was in flight (a pause, say).
 */
export async function noteWake(id: string, at: Date): Promise<void> {
  await db().set(wakeKey(id), at.toISOString(), { ex: DEVICE_TTL });
}
