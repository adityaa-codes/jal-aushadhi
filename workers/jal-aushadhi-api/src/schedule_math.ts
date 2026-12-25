// Timezone-aware medicine slot and hydration deficit math matching Medicine & UserSettings models.

import type { HydrationProfileRow, MedicineRow } from "./env";

const WEEKDAY_MAP: Record<string, number> = {
  mon: 1,
  monday: 1,
  tue: 2,
  tues: 2,
  tuesday: 2,
  wed: 3,
  wednesday: 3,
  thu: 4,
  thur: 4,
  thurs: 4,
  thursday: 4,
  fri: 5,
  friday: 5,
  sat: 6,
  saturday: 6,
  sun: 7,
  sunday: 7,
};

const ALL_DAYS = new Set([1, 2, 3, 4, 5, 6, 7]);
const WORK_DAYS = new Set([1, 2, 3, 4, 5]);
const WEEKEND_DAYS = new Set([6, 7]);

export interface LocalParts {
  year: number;
  month: number; // 1..12
  day: number; // 1..31
  hour: number; // 0..23
  minute: number; // 0..59
  isoWeekday: number; // 1=Mon..7=Sun
}

export function getLocalParts(utcMs: number, timeZone: string): LocalParts {
  const formatter = new Intl.DateTimeFormat("en-US", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    weekday: "short",
    hour12: false,
  });
  const parts = formatter.formatToParts(new Date(utcMs));
  const lookup = (type: string): string => parts.find((p) => p.type === type)?.value ?? "";
  const weekdayShort = lookup("weekday").toLowerCase().slice(0, 3);
  const rawHour = Number.parseInt(lookup("hour"), 10);
  return {
    year: Number.parseInt(lookup("year"), 10),
    month: Number.parseInt(lookup("month"), 10),
    day: Number.parseInt(lookup("day"), 10),
    hour: rawHour === 24 ? 0 : rawHour,
    minute: Number.parseInt(lookup("minute"), 10),
    isoWeekday: WEEKDAY_MAP[weekdayShort] ?? 1,
  };
}

/** Converts a wall-clock date/time in [timeZone] to UTC epoch milliseconds. */
export function localWallClockToUtcMs(
  year: number,
  month: number,
  day: number,
  hour: number,
  minute: number,
  timeZone: string,
): number {
  const naiveUtc = Date.UTC(year, month - 1, day, hour, minute, 0, 0);
  const firstParts = getLocalParts(naiveUtc, timeZone);
  const firstAsUtc = Date.UTC(
    firstParts.year,
    firstParts.month - 1,
    firstParts.day,
    firstParts.hour,
    firstParts.minute,
    0,
    0,
  );
  const offset1 = firstAsUtc - naiveUtc;
  const candidate = naiveUtc - offset1;
  // Second pass settles DST boundaries cleanly.
  const secondParts = getLocalParts(candidate, timeZone);
  const secondAsUtc = Date.UTC(
    secondParts.year,
    secondParts.month - 1,
    secondParts.day,
    secondParts.hour,
    secondParts.minute,
    0,
    0,
  );
  return candidate - (secondAsUtc - naiveUtc);
}

export function addLocalDays(
  parts: Pick<LocalParts, "year" | "month" | "day">,
  deltaDays: number,
): { year: number; month: number; day: number } {
  const dt = new Date(Date.UTC(parts.year, parts.month - 1, parts.day + deltaDays));
  return {
    year: dt.getUTCFullYear(),
    month: dt.getUTCMonth() + 1,
    day: dt.getUTCDate(),
  };
}

export function parseHhMm(hhmm: string): number {
  const [hStr, mStr] = hhmm.split(":");
  const h = Number.parseInt(hStr ?? "0", 10);
  const m = Number.parseInt(mStr ?? "0", 10);
  return (Number.isFinite(h) ? h : 0) * 60 + (Number.isFinite(m) ? m : 0);
}

export function isAsNeeded(frequency: string): boolean {
  const freq = frequency.trim().toLowerCase();
  return freq.includes("as needed") || freq === "prn";
}

export function scheduledWeekdays(frequency: string): Set<number> {
  if (isAsNeeded(frequency)) return new Set();
  const freq = frequency.trim().toLowerCase();
  if (freq.includes("weekdays")) return WORK_DAYS;
  if (freq.includes("weekends")) return WEEKEND_DAYS;
  const parsed = new Set<number>();
  for (const match of freq.matchAll(/[a-z]+/g)) {
    const day = WEEKDAY_MAP[match[0]];
    if (day !== undefined) parsed.add(day);
  }
  return parsed.size > 0 ? parsed : ALL_DAYS;
}

export function expectedDailyDoses(frequency: string): number {
  if (isAsNeeded(frequency)) return 0;
  const freq = frequency.trim().toLowerCase();
  return freq.includes("twice") || freq.includes("2x") ? 2 : 1;
}

/** Finds upcoming UTC slot instants for [med] over the next 2 days starting from [fromUtcMs]. */
export function upcomingMedicineSlotsUtc(
  med: Pick<MedicineRow, "is_active" | "deleted_at_ms" | "frequency" | "scheduled_time">,
  timeZone: string,
  fromUtcMs: number,
  lookbackMs = 0,
): number[] {
  if (med.is_active !== 1 || med.deleted_at_ms !== null || isAsNeeded(med.frequency)) {
    return [];
  }
  const days = scheduledWeekdays(med.frequency);
  const totalMinutes = parseHhMm(med.scheduled_time);
  const baseHour = Math.floor(totalMinutes / 60) % 24;
  const baseMin = totalMinutes % 60;
  const twice = expectedDailyDoses(med.frequency) >= 2;
  const nowParts = getLocalParts(fromUtcMs, timeZone);

  const slots: number[] = [];
  for (let delta = -1; delta <= 2; delta += 1) {
    const date = addLocalDays(nowParts, delta);
    const probeMs = localWallClockToUtcMs(date.year, date.month, date.day, 12, 0, timeZone);
    const isoWeekday = getLocalParts(probeMs, timeZone).isoWeekday;
    if (!days.has(isoWeekday)) continue;

    const primary = localWallClockToUtcMs(date.year, date.month, date.day, baseHour, baseMin, timeZone);
    slots.push(primary);
    if (twice) {
      const secondaryHour = (baseHour + 12) % 24;
      slots.push(localWallClockToUtcMs(date.year, date.month, date.day, secondaryHour, baseMin, timeZone));
    }
  }
  return slots
    .filter((ms) => ms >= fromUtcMs - lookbackMs)
    .sort((a, b) => a - b);
}

export function effectiveDailyTargetMl(
  profile: Pick<
    HydrationProfileRow,
    "body_weight_kg" | "calorie_target" | "activity_level" | "custom_target_water_ml"
  >,
): number {
  if (profile.custom_target_water_ml !== null) return profile.custom_target_water_ml;
  const baseFromWeight = profile.body_weight_kg * 35;
  const metabolic = (profile.calorie_target / 100) * 15;
  const level = profile.activity_level.toLowerCase();
  const bonus = level === "moderate" ? 200 : level === "intense" ? 450 : 0;
  return Math.round((baseFromWeight + metabolic + bonus) / 50) * 50;
}

export function mealPauseRangesMinutes(
  profile: Pick<
    HydrationProfileRow,
    "breakfast_time" | "lunch_time" | "dinner_time" | "pause_before_meal_minutes" | "pause_after_meal_minutes"
  >,
): Array<[number, number]> {
  const meals = [profile.breakfast_time, profile.lunch_time, profile.dinner_time];
  return meals.map((m) => {
    const center = parseHhMm(m);
    return [
      Math.max(0, center - profile.pause_before_meal_minutes),
      Math.min(24 * 60, center + profile.pause_after_meal_minutes),
    ];
  });
}

function shiftPastMealPause(minuteOfDay: number, pauses: Array<[number, number]>, sleepMin: number): number {
  let cursor = minuteOfDay;
  for (let i = 0; i < 4; i += 1) {
    const hit = pauses.find(([start, end]) => cursor >= start && cursor < end);
    if (!hit) break;
    cursor = hit[1];
  }
  return Math.min(cursor, Math.max(0, sleepMin - 15));
}

export function isMinuteInMealPause(minuteOfDay: number, pauses: Array<[number, number]>): boolean {
  return pauses.some(([start, end]) => minuteOfDay >= start && minuteOfDay < end);
}

/** Computes the two daily hydration checkpoint UTC timestamps (midpoint and 2h before sleep, shifted past meal pauses). */
export function nextHydrationCheckpointsUtc(
  profile: HydrationProfileRow,
  fromUtcMs: number,
): number[] {
  const wakeMin = parseHhMm(profile.wake_time);
  let sleepMin = parseHhMm(profile.sleep_time);
  if (sleepMin <= wakeMin) sleepMin = Math.min(23 * 60 + 55, wakeMin + 12 * 60);
  const pauses = mealPauseRangesMinutes(profile);

  const midpoint = shiftPastMealPause(Math.round((wakeMin + sleepMin) / 2), pauses, sleepMin);
  const evening = shiftPastMealPause(Math.max(wakeMin + 60, sleepMin - 120), pauses, sleepMin);
  const mins = Array.from(new Set([midpoint, evening])).sort((a, b) => a - b);

  const nowParts = getLocalParts(fromUtcMs, profile.timezone_id);
  const results: number[] = [];
  for (let delta = 0; delta <= 1; delta += 1) {
    const date = addLocalDays(nowParts, delta);
    for (const m of mins) {
      const utc = localWallClockToUtcMs(
        date.year,
        date.month,
        date.day,
        Math.floor(m / 60),
        m % 60,
        profile.timezone_id,
      );
      if (utc > fromUtcMs) results.push(utc);
    }
  }
  return results;
}

/** Active non-pause elapsed fraction between wake and sleep for linear hydration target curve. */
export function expectedWaterIntakeAtMinute(
  profile: HydrationProfileRow,
  minuteOfDay: number,
): number {
  const wakeMin = parseHhMm(profile.wake_time);
  let sleepMin = parseHhMm(profile.sleep_time);
  if (sleepMin <= wakeMin) sleepMin = Math.min(23 * 60 + 55, wakeMin + 12 * 60);
  const pauses = mealPauseRangesMinutes(profile);

  let totalActive = 0;
  let elapsedActive = 0;
  for (let m = wakeMin; m < sleepMin; m += 5) {
    if (!isMinuteInMealPause(m, pauses)) {
      totalActive += 5;
      if (m < minuteOfDay) elapsedActive += 5;
    }
  }
  if (totalActive <= 0) return 0;
  return Math.round((effectiveDailyTargetMl(profile) * elapsedActive) / totalActive);
}

export function startAndEndOfLocalDayUtc(utcMs: number, timeZone: string): [number, number] {
  const p = getLocalParts(utcMs, timeZone);
  const start = localWallClockToUtcMs(p.year, p.month, p.day, 0, 0, timeZone);
  const next = addLocalDays(p, 1);
  const end = localWallClockToUtcMs(next.year, next.month, next.day, 0, 0, timeZone);
  return [start, end];
}

export function isWithinQuietHours(
  utcMs: number,
  timeZone: string,
  quietStartHhmm: string | null,
  quietEndHhmm: string | null,
): boolean {
  if (!quietStartHhmm || !quietEndHhmm) return false;
  const start = parseHhMm(quietStartHhmm);
  const end = parseHhMm(quietEndHhmm);
  if (start === end) return false;
  const p = getLocalParts(utcMs, timeZone);
  const cur = p.hour * 60 + p.minute;
  if (start < end) {
    return cur >= start && cur < end;
  }
  return cur >= start || cur < end;
}
