// The widget payload agrees with Home, Recovery, Healthspan and the shell status it is built from, keeps the example's
// shape, and on an empty account is every metric null with a reason code.
import fs from "node:fs";
import path from "node:path";
import { beforeAll, describe, expect, it } from "vitest";
import { REASON_CODES } from "@/lib/reasons";
import type { Db } from "../db";
import { ctxFor, freshDb, seeded } from "../testing";
import { todayOf } from "./common";
import { getHealthspan } from "./health";
import { getHome } from "./home";
import { getRecovery } from "./recovery";
import { getShellStatus } from "./settings";
import type { Metric } from "./types";
import example from "./widget.example.json";
import { getWidgetSummary, type WidgetSummary } from "./widget";

const METRICS = ["recovery", "hrv", "rhr", "sleep", "asleepMin", "strain", "energy", "stress", "monitor", "planner", "pulseAge"] as const;

/** toEqual reads an undefined key as absent. */
const untagged = <T>(m: Metric<T>) => ({ ...m, tags: undefined });

/** Every key path in `x`, arrays as `[]` over their first element; null values add no paths below them. */
function paths(x: unknown, at = ""): string[] {
  if (Array.isArray(x)) return x.length ? paths(x[0], `${at}[]`) : [`${at}[]`];
  if (x === null || typeof x !== "object") return [];
  return Object.entries(x).flatMap(([k, v]) => [`${at}.${k}`, ...paths(v, `${at}.${k}`)]);
}

describe("getWidgetSummary on the seeded demo", () => {
  let db: Db;
  let w: WidgetSummary;
  beforeAll(async () => {
    db = await seeded();
    w = await getWidgetSummary(ctxFor(db));
  });

  it("is today's Home, number for number", async () => {
    const ctx = ctxFor(db);
    const today = todayOf(ctx);
    const home = await getHome(today, ctx);
    expect(w.day).toBe(today);
    expect(w.generatedAt).toBe(ctx.now * 1000);
    expect(w.recovery).toEqual(untagged(home.dials.recovery));
    expect(w.sleep).toEqual(untagged(home.dials.sleep));
    expect(w.strain).toEqual(untagged(home.dials.strain));
    expect(w.strainTarget).toEqual(home.dials.strainTarget && { low: home.dials.strainTarget[0], high: home.dials.strainTarget[1] });
    expect(w.dialsReason).toEqual(home.dials.reason);
    expect(w.recoveryWeek).toEqual(home.strip.slice(-7).map((d) => ({ day: d.day, value: d.recovery })));
    expect(w.stress).toEqual(home.stress);
    expect(w.monitor).toEqual(home.monitor);
    const eb = home.energyBank.value!;
    expect(w.energy.value).toMatchObject({ current: eb.current, startLevel: eb.startLevel, startAt: eb.startAt, charged: eb.charged, drained: eb.drained });
    const plan = home.tonight.value!;
    expect(w.planner.value).toEqual({ needMin: plan.needMin, wakeAt: plan.wakeAt, plans: plan.plans.map((p) => ({ ...p, label: undefined })) });
  });

  it("thins the Energy Bank curve to 15 minutes from wake, at most 80 points, ending on the latest", async () => {
    const ctx = ctxFor(db);
    const full = (await getHome(todayOf(ctx), ctx)).energyBank.value!.curve;
    const curve = w.energy.value!.curve;
    expect(curve.length).toBeGreaterThan(2);
    expect(curve.length).toBeLessThanOrEqual(80);
    expect(curve[0]).toEqual(full[0]);
    expect(curve.at(-1)).toEqual(full.at(-1));
    for (const p of curve.slice(1, -1)) expect((p.t - curve[0].t) % (15 * 60_000)).toBe(0);
  });

  it("takes HRV and RHR from Recovery, Pulse Age from Healthspan and sync from the shell", async () => {
    const ctx = ctxFor(db);
    const rec = await getRecovery(todayOf(ctx), ctx);
    expect(w.hrv).toEqual(untagged(rec.contributors.find((c) => c.key === "hrv")!.metric));
    expect(w.rhr).toEqual(untagged(rec.contributors.find((c) => c.key === "rhr")!.metric));
    const hs = (await getHealthspan(todayOf(ctx), ctx)).result;
    expect(w.pulseAge).toEqual({ ...untagged(hs), value: hs.value && { pulseAge: hs.value.pulseAge, deltaYears: hs.value.deltaYears } });
    const shell = await getShellStatus(ctx);
    expect(w.sync).toEqual({ lastSuccessAt: shell.sync.lastSuccessAt, state: shell.sync.state, connection: shell.connection });
    expect(w.timeZone).toBe(ctx.timeZone);
    expect(w.timeFormat).toBe(ctx.profile.timeFormat);
  });

  it("has exactly the example's keys and survives JSON unchanged (no NaN, no tags)", () => {
    expect(new Set(paths(w))).toEqual(new Set(paths(example)));
    expect(JSON.parse(JSON.stringify(w))).toEqual(w);
  });
});

describe("getWidgetSummary on an account with no data", () => {
  it("answers every metric as null with a reason code, and no target, week or reason gaps filled in", async () => {
    const w = await getWidgetSummary(ctxFor(await freshDb({ install: false })));
    for (const key of METRICS) {
      expect(w[key].value, key).toBeNull();
      expect(REASON_CODES, key).toContain(w[key].reason);
    }
    expect(w.strainTarget).toBeNull();
    expect(w.recoveryWeek.map((d) => d.value)).toEqual(Array(7).fill(null));
    expect(REASON_CODES).toContain(w.dialsReason?.reason);
    expect(JSON.parse(JSON.stringify(w))).toEqual(w);
  });
});

describe("widget.example.json", () => {
  it("is byte for byte the fixture the Swift model decodes", () => {
    const read = (...p: string[]) => fs.readFileSync(path.join(import.meta.dirname, ...p), "utf8");
    expect(read("../../../mobile/ios/App/WidgetUI/Tests/WidgetModelTests/Fixtures/summary.json")).toBe(read("widget.example.json"));
  });
});
