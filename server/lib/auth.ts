import { timingSafeEqual } from "node:crypto";

/** Constant-time check of `Authorization: Bearer <expected>`. */
export function hasBearer(request: Request, expected: string | undefined): boolean {
  if (!expected) return false;
  const given = (request.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  const a = Buffer.from(given);
  const b = Buffer.from(expected);
  return a.length === b.length && timingSafeEqual(a, b);
}

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}
