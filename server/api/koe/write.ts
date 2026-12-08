import Anthropic from "@anthropic-ai/sdk";
import { hasBearer, json } from "../../lib/auth.js";
import { parseWrite, write } from "../../lib/writer.js";

/** Claude rewords one of Koe's messages (the app keeps its own wording if this fails). */
export async function POST(request: Request): Promise<Response> {
  if (!hasBearer(request, process.env.APP_TOKEN)) return json({ error: "unauthorized" }, 401);
  const apiKey = process.env.ANTHROPIC_API_KEY;
  if (!apiKey) return json({ error: "not configured" }, 503);
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json({ error: "invalid JSON" }, 400);
  }
  const parsed = parseWrite(body);
  if (!parsed) return json({ error: "invalid request" }, 400);
  try {
    const text = await write(parsed, apiKey);
    return text ? json({ text }) : json({ error: "refused" }, 422);
  } catch (error) {
    if (error instanceof Anthropic.RateLimitError) return json({ error: "busy" }, 429);
    if (error instanceof Anthropic.APIError) return json({ error: "upstream" }, 502);
    throw error;
  }
}
