import type { NextRequest } from "next/server";
import { requestUser } from "@/server/auth";
import { getDb } from "@/server/db";
import { ctxOf } from "@/server/queries/common";
import { getWidgetSummary } from "@/server/queries/widget";

/**
 * The iOS widgets' poll: the signed-in user's WidgetSummary for today. A pure read; the worker's 15 minute cycle keeps the
 * data fresh. Behind the sign-in proxy; the handler checks the session itself.
 */
export async function GET(req: NextRequest) {
  const user = await requestUser(req);
  if (!user) return Response.json({ error: "signed_out" }, { status: 401 });
  const ctx = await ctxOf(getDb(), user.userId).catch((e: unknown) => {
    if (e instanceof Error && e.message === "profile_missing") return null;
    throw e;
  });
  if (!ctx) return Response.json({ error: "profile_missing" }, { status: 409 });
  return Response.json(await getWidgetSummary(ctx), { headers: { "cache-control": "no-store" } });
}
