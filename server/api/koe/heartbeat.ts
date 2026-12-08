import { apnsConfigured, send } from "../../lib/apns.js";
import { hasBearer, json } from "../../lib/auth.js";
import { dueItems, needsWake } from "../../lib/device.js";
import { claim, deviceIds, forgetDevice, loadDevice, noteWake, release } from "../../lib/store.js";

/**
 * Koe's always-on heartbeat, every 15 minutes (vercel.json `schedules`): sends each device the
 * messages whose time has come, once each, and wakes the phone every few hours so Koe's runtime
 * runs there (dreaming, signals, rewording) even when the app is never opened.
 */
export async function POST(request: Request): Promise<Response> {
  // Path schedules send `Authorization: Bearer $CRON_SECRET`.
  if (!hasBearer(request, process.env.CRON_SECRET)) return json({ error: "unauthorized" }, 401);
  if (!apnsConfigured()) return json({ error: "APNs is not configured" }, 503);
  const now = new Date();
  let sent = 0;
  let woken = 0;
  for (const id of await deviceIds()) {
    const device = await loadDevice(id);
    if (!device) {
      await forgetDevice(id);
      continue;
    }
    for (const item of dueItems(device, now)) {
      if (!(await claim(id, item.id))) continue;
      const result = await send({
        deviceToken: device.deviceToken,
        environment: device.environment,
        alert: { title: item.title, body: item.body },
        collapseId: item.id,
        reference: item.id,
      });
      if (result.gone) {
        await forgetDevice(id);
        break;
      }
      if (result.ok) sent += 1;
      else await release(id, item.id);
    }
    if (needsWake(device, now)) {
      const result = await send({ deviceToken: device.deviceToken, environment: device.environment });
      if (result.gone) {
        await forgetDevice(id);
        continue;
      }
      await noteWake(id, device, now);
      if (result.ok) woken += 1;
    }
  }
  return json({ sent, woken });
}

export const GET = POST;
