import { connect } from "node:http2";
import { createPrivateKey, sign } from "node:crypto";

/**
 * Apple Push Notification service over HTTP/2 with a token (.p8) key.
 * Env: APNS_KEY (the .p8 contents, or base64 of it), APNS_KEY_ID, APNS_TEAM_ID, APNS_BUNDLE_ID.
 */
export interface PushResult {
  ok: boolean;
  status: number;
  reason?: string;
  /** The token is dead (app deleted or token rotated): forget the device. */
  gone: boolean;
}

let cachedJwt: { token: string; at: number } | undefined;

function base64url(input: Buffer | string): string {
  return Buffer.from(input).toString("base64url");
}

function providerToken(): string {
  // Apple accepts a token for up to an hour and rejects refreshing more than every 20 minutes.
  if (cachedJwt && Date.now() - cachedJwt.at < 40 * 60_000) return cachedJwt.token;
  const keyId = process.env.APNS_KEY_ID ?? "";
  const teamId = process.env.APNS_TEAM_ID ?? "";
  let pem = process.env.APNS_KEY ?? "";
  if (!pem.includes("BEGIN PRIVATE KEY")) pem = Buffer.from(pem, "base64").toString("utf8");
  const header = base64url(JSON.stringify({ alg: "ES256", kid: keyId }));
  const claims = base64url(JSON.stringify({ iss: teamId, iat: Math.floor(Date.now() / 1000) }));
  const signature = sign("sha256", Buffer.from(`${header}.${claims}`), {
    key: createPrivateKey(pem),
    dsaEncoding: "ieee-p1363",
  });
  const token = `${header}.${claims}.${base64url(signature)}`;
  cachedJwt = { token, at: Date.now() };
  return token;
}

export function apnsConfigured(): boolean {
  return Boolean(process.env.APNS_KEY && process.env.APNS_KEY_ID && process.env.APNS_TEAM_ID && process.env.APNS_BUNDLE_ID);
}

export interface Push {
  deviceToken: string;
  environment: "sandbox" | "production";
  /** Visible alert, or a silent background wake when omitted. */
  alert?: { title: string; body: string };
  /** Collapses duplicates on the device (e.g. the schedule id). */
  collapseId?: string;
  reference?: string;
}

export async function send(push: Push): Promise<PushResult> {
  const host = push.environment === "sandbox" ? "https://api.sandbox.push.apple.com" : "https://api.push.apple.com";
  const payload = push.alert
    ? {
        aps: {
          alert: push.alert,
          sound: "default",
          category: "koelife.koe",
          "thread-id": "koe",
          "interruption-level": "active",
        },
        reference: push.reference ?? "",
      }
    : { aps: { "content-available": 1 } };
  const headers: Record<string, string> = {
    ":method": "POST",
    ":path": `/3/device/${push.deviceToken}`,
    authorization: `bearer ${providerToken()}`,
    "apns-topic": process.env.APNS_BUNDLE_ID ?? "",
    "apns-push-type": push.alert ? "alert" : "background",
    "apns-priority": push.alert ? "10" : "5",
    "content-type": "application/json",
  };
  if (push.collapseId) headers["apns-collapse-id"] = push.collapseId.slice(0, 64);

  return new Promise((resolve) => {
    const client = connect(host);
    client.on("error", () => resolve({ ok: false, status: 0, reason: "connection", gone: false }));
    const request = client.request(headers);
    let status = 0;
    let body = "";
    request.setEncoding("utf8");
    request.on("response", (responseHeaders) => {
      status = Number(responseHeaders[":status"] ?? 0);
    });
    request.on("data", (chunk: string) => {
      body += chunk;
    });
    request.on("end", () => {
      client.close();
      let reason: string | undefined;
      try {
        reason = body ? (JSON.parse(body) as { reason?: string }).reason : undefined;
      } catch {
        reason = undefined;
      }
      const gone = status === 410 || reason === "BadDeviceToken" || reason === "Unregistered";
      resolve({ ok: status === 200, status, reason, gone });
    });
    request.on("error", () => {
      client.close();
      resolve({ ok: false, status, reason: "stream", gone: false });
    });
    request.end(JSON.stringify(payload));
  });
}
