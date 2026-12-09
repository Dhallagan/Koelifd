import { hasBearer, json } from "../../lib/auth.js";
import { deviceId, parseDevice } from "../../lib/device.js";
import { saveDevice } from "../../lib/store.js";

/** The phone hands over its push token and the next few days of Koe's messages. */
export async function POST(request: Request): Promise<Response> {
  if (!hasBearer(request, process.env.APP_TOKEN)) return json({ error: "unauthorized" }, 401);
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json({ error: "invalid JSON" }, 400);
  }
  const device = parseDevice(body, new Date());
  if (!device) return json({ error: "invalid snapshot" }, 400);
  await saveDevice(deviceId(device.deviceToken), device);
  return json({ ok: true, items: device.items.length });
}
