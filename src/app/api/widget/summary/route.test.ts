// The widget poll: the session check, the profile gate, and only the caller's own numbers.
import { sql } from "drizzle-orm";
import { NextRequest } from "next/server";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import type { Db } from "@/server/db";
import { saveProfile } from "@/server/profile";
import { addUser, ctxFor, NOW, PROFILE, seeded, USER } from "@/server/testing";
import { getWidgetSummary, type WidgetSummary } from "@/server/queries/widget";
import { GET } from "./route";

const h = vi.hoisted(() => ({ db: undefined as unknown, user: null as unknown }));
vi.mock("@/server/db", async (orig) => ({ ...(await orig<object>()), getDb: () => h.db as Db }));
vi.mock("@/server/auth", async (orig) => ({ ...(await orig<object>()), requestUser: async () => h.user }));

const as = (userId: number | null) => {
  h.user = userId === null ? null : { userId, email: "me@example.com", name: "Me", username: "me", image: null };
  return GET(new NextRequest("http://pulse:3000/api/widget/summary"));
};

let mine: WidgetSummary;
let other: number;
let stranger: number;

beforeAll(async () => {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(NOW * 1000);
  const db = (h.db = await seeded());
  await saveProfile(db, USER, PROFILE);
  mine = await getWidgetSummary(ctxFor(db));
  other = await addUser(db);
  await saveProfile(db, other, PROFILE);
  await db.execute(sql`insert into daily_scores (user_id, day, scoring_version, recovery)
    select ${other}, day, scoring_version, jsonb_set(recovery, '{value}', '7.77') from daily_scores where user_id = ${USER} and day = ${mine.day}`);
  stranger = await addUser(db);
});
afterAll(() => vi.useRealTimers());

describe("GET /api/widget/summary", () => {
  it("refuses a request without a session (401)", async () => {
    const res = await as(null);
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ error: "signed_out" });
  });

  it("answers 409 before onboarding", async () => {
    const res = await as(stranger);
    expect(res.status).toBe(409);
    expect(await res.json()).toEqual({ error: "profile_missing" });
  });

  it("answers the signed-in user's summary, uncached, unchanged by other users' rows", async () => {
    const res = await as(USER);
    expect(res.status).toBe(200);
    expect(res.headers.get("cache-control")).toBe("no-store");
    expect(await res.json()).toEqual(mine);
  });

  it("answers another user only their own numbers", async () => {
    const theirs: WidgetSummary = await (await as(other)).json();
    expect(theirs.recovery.value).toBe(7.77);
    expect(theirs.recoveryWeek.map((d) => d.value)).toEqual([null, null, null, null, null, null, 7.77]);
    expect(theirs.sleep.value).toBeNull();
  });
});
