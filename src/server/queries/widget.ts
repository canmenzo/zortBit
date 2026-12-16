// The iOS widgets' one payload: today's Home numbers for the signed-in user, built from the same helpers Home uses so the two
// never disagree. Codes and numbers only; the widget owns its copy.
import type { TimeFormat } from "@/lib/format";
import type { ReasonCode } from "@/lib/reasons";
import { addDays } from "../time";
import { energyBankVM, monitorSummary } from "./home";
import { getHealthspan } from "./health";
import { contributors } from "./recovery";
import { getShellStatus } from "./settings";
import { finite, loadDays, loadSeries, maybe, planVM, type QueryCtx, recoveryMetric, sleepMetric, strainMetric, stressNow, todayOf, vitalReason } from "./common";
import type { Metric, ShellStatusVM } from "./types";

/** A projection of Metric<T>: tags are dropped, nothing else changes. */
export type WidgetMetric<T> = Omit<Metric<T>, "tags">;

export type WidgetSummary = {
  v: 1;
  /** Server clock, epoch ms. */
  generatedAt: number;
  day: string;
  timeZone: string;
  timeFormat: TimeFormat;
  sync: { lastSuccessAt: number | null; state: ShellStatusVM["sync"]["state"]; connection: ShellStatusVM["connection"] };
  /** Home's one reason line: Recovery's, else Sleep's, else Strain's (HomeVM.dials.reason). */
  dialsReason: { reason: ReasonCode; nightsLeft?: number } | null;
  recovery: WidgetMetric<number>;
  hrv: WidgetMetric<number>;
  rhr: WidgetMetric<number>;
  /** 7 days ending today, oldest first. */
  recoveryWeek: { day: string; value: number | null }[];
  sleep: WidgetMetric<number>;
  asleepMin: WidgetMetric<number>;
  /** 0 to 21. */
  strain: WidgetMetric<number>;
  strainTarget: { low: number; high: number } | null;
  energy: WidgetMetric<{ current: number; startLevel: number; startAt: number; charged: number; drained: number; curve: { t: number; v: number }[] }>;
  stress: WidgetMetric<{ value: number; level: "low" | "medium" | "high"; at: number | null; dayAverage: boolean }>;
  monitor: WidgetMetric<{ inRange: number; total: number; flagged: number }>;
  planner: WidgetMetric<{ needMin: number; wakeAt: number; plans: { key: "peak" | "perform" | "get_by"; share: number; sleepMin: number; bedtimeAt: number }[] }>;
  pulseAge: WidgetMetric<{ pulseAge: number; deltaYears: number }>;
};

const CURVE_STEP_MS = 15 * 60_000;
const CURVE_MAX = 80;

function project<T, U>(m: Metric<T>, f: (v: T) => U): WidgetMetric<U> {
  return { value: m.value === null ? null : f(m.value), reason: m.reason, provisional: m.provisional, ...(m.nightsLeft !== undefined && { nightsLeft: m.nightsLeft }) };
}

const plain = <T>(m: Metric<T>): WidgetMetric<T> => project(m, (v) => v);

/** Every 15 minutes from the first point, at most CURVE_MAX points, always ending on the latest one. */
function thin(curve: { t: number; v: number }[]): { t: number; v: number }[] {
  if (!curve.length) return [];
  const t0 = curve[0].t;
  const quarter = curve.filter((p) => (p.t - t0) % CURVE_STEP_MS === 0);
  const stride = Math.ceil(quarter.length / CURVE_MAX);
  const out = quarter.filter((_, i) => i % stride === 0).slice(0, CURVE_MAX - 1);
  const last = curve[curve.length - 1];
  return out[out.length - 1] === last ? out : [...out, last];
}

export async function getWidgetSummary(ctx: QueryCtx): Promise<WidgetSummary> {
  const today = todayOf(ctx);
  const [rows, ebSeries, healthspan, shell] = await Promise.all([
    loadDays(ctx, addDays(today, -6), today),
    loadSeries(ctx, today, "energy_bank"),
    getHealthspan(today, ctx),
    getShellStatus(ctx),
  ]);
  const row = rows.get(today);
  const recovery = recoveryMetric(row, true);
  const sleep = sleepMetric(row, true);
  const strain = strainMetric(row);
  const firstReason = [recovery, sleep, strain].find((m) => m.value == null);
  const cs = contributors(row, true);
  const contributor = (key: "hrv" | "rhr") => cs.find((c) => c.key === key)!.metric;
  const target = row?.strainTarget?.reason === null ? { low: row.strainTarget.low, high: row.strainTarget.high } : null;

  return {
    v: 1,
    generatedAt: ctx.now * 1000,
    day: today,
    timeZone: ctx.timeZone,
    timeFormat: ctx.profile.timeFormat,
    sync: { lastSuccessAt: shell.sync.lastSuccessAt, state: shell.sync.state, connection: shell.connection },
    dialsReason: firstReason ? { reason: firstReason.reason!, ...(firstReason.nightsLeft !== undefined && { nightsLeft: firstReason.nightsLeft }) } : null,
    recovery: plain(recovery),
    hrv: plain(contributor("hrv")),
    rhr: plain(contributor("rhr")),
    recoveryWeek: Array.from({ length: 7 }, (_, k) => {
      const d = addDays(today, k - 6);
      const v = rows.get(d)?.recovery?.value;
      return { day: d, value: finite(v) ? v : null };
    }),
    sleep: plain(sleep),
    asleepMin: plain(maybe(row?.sleep?.main?.asleepMin, sleep.reason ?? vitalReason(row, true))),
    strain: plain(strain),
    strainTarget: target,
    energy: project(energyBankVM(ctx, row, today, true, ebSeries), (e) => ({
      current: e.current,
      startLevel: e.startLevel,
      startAt: e.startAt,
      charged: e.charged,
      drained: e.drained,
      curve: thin(e.curve.flatMap((p) => (p.v === null ? [] : [{ t: p.t, v: p.v }]))),
    })),
    stress: plain(stressNow(row, true)),
    monitor: plain(monitorSummary(row, true)),
    planner: project(planVM(ctx, row, true), (p) => ({
      needMin: p.needMin,
      wakeAt: p.wakeAt,
      plans: p.plans.map((x) => ({ key: x.key, share: x.share, sleepMin: x.sleepMin, bedtimeAt: x.bedtimeAt })),
    })),
    pulseAge: project(healthspan.result, (r) => ({ pulseAge: r.pulseAge, deltaYears: r.deltaYears })),
  };
}
