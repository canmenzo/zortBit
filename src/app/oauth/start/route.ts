import type { NextRequest } from "next/server";
import { KIND_TYPES, LOG_KINDS, scopeUrl } from "@/lib/log";
import { requestUser } from "@/server/auth";
import { getConfig } from "@/server/config";
import { getDb } from "@/server/db";
import { appOrigin, authUrl, createState, hasGrant, heldWriteScopes, missingScopes, READ_SCOPES, redirectUri } from "@/server/sources/google/oauth";

/**
 * Connect Google: redirects to consent. Needs a Pulse session (the account signs in with its own password; Google
 * only feeds the data); the state is bound to that user. `?switch=1` always shows the account chooser and consent,
 * to connect a different account. `?log=<kind>` (a Journal › Log sheet) adds that kind's write scopes; write scopes
 * already held are asked for again every time, so a reconsent never drops logging. 404 on a demo instance (`google`
 * is null unless DATA_SOURCE=google).
 */
export async function GET(request: NextRequest) {
  const { google } = getConfig();
  if (!google) return new Response("Not found", { status: 404 });
  const origin = appOrigin(request, google.appUrl);
  const user = await requestUser(request);
  if (!user) return Response.redirect(`${origin}/login`, 302);
  const db = getDb();
  const [grant, missing, held] = await Promise.all([hasGrant(db, user.userId), missingScopes(db, user.userId), heldWriteScopes(db, user.userId)]);
  const params = request.nextUrl.searchParams;
  const kind = LOG_KINDS.find((k) => k === params.get("log"));
  const asked = kind ? KIND_TYPES[kind].map(scopeUrl) : [];
  const url = authUrl({
    clientId: google.clientId,
    redirectUri: redirectUri(origin),
    state: createState(user.userId),
    scopes: [...new Set([...READ_SCOPES, ...held, ...asked])],
    // Only a consent screen returns a refresh token for a new scope set, and the scope list stored with it: so a grant
    // missing a read scope, a write scope not yet held, and a switch (a new account has no grant yet) all go through it.
    prompt: !params.has("switch") && grant && !missing.length && asked.every((s) => held.includes(s)) ? "select_account" : "consent",
  });
  return Response.redirect(url, 302);
}
