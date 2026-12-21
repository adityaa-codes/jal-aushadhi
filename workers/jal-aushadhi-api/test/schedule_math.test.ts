import { describe, expect, it } from "vitest";
import {
  effectiveDailyTargetMl,
  expectedWaterIntakeAtMinute,
  getLocalParts,
  localWallClockToUtcMs,
  nextHydrationCheckpointsUtc,
  upcomingMedicineSlotsUtc,
} from "../src/schedule_math";
import type { HydrationProfileRow } from "../src/env";

const istProfile: HydrationProfileRow = {
  owner_user_id: "u1",
  body_weight_kg: 68,
  calorie_target: 2100,
  activity_level: "moderate",
  wake_time: "07:00",
  sleep_time: "23:00",
  breakfast_time: "08:00",
  lunch_time: "13:00",
  dinner_time: "20:00",
  pause_before_meal_minutes: 30,
  pause_after_meal_minutes: 45,
  custom_target_water_ml: null,
  timezone_id: "Asia/Kolkata",
  server_rev: 1,
  last_modified_by_user_id: "u1",
  updated_at_ms: 0,
};

describe("schedule_math", () => {
  it("matches Dart UserSettings.computedDailyTargetMl formula", () => {
    // 68*35 (2380) + (2100/100)*15 (315) + 200 = 2895 -> nearest 50 = 2900
    expect(effectiveDailyTargetMl(istProfile)).toBe(2900);
    expect(effectiveDailyTargetMl({ ...istProfile, custom_target_water_ml: 2400 })).toBe(2400);
  });

  it("converts Asia/Kolkata wall clock to UTC accurately", () => {
    const utcMs = localWallClockToUtcMs(2026, 12, 21, 8, 30, "Asia/Kolkata");
    const back = getLocalParts(utcMs, "Asia/Kolkata");
    expect(back.year).toBe(2026);
    expect(back.month).toBe(12);
    expect(back.day).toBe(21);
    expect(back.hour).toBe(8);
    expect(back.minute).toBe(30);
    // IST is UTC+5:30 -> 08:30 IST == 03:00 UTC
    const utc = new Date(utcMs);
    expect(utc.getUTCHours()).toBe(3);
    expect(utc.getUTCMinutes()).toBe(0);
  });

  it("handles twice-daily medicine slots and skips PRN", () => {
    const fromUtc = localWallClockToUtcMs(2026, 12, 21, 6, 0, "Asia/Kolkata");
    const twiceSlots = upcomingMedicineSlotsUtc(
      { is_active: 1, deleted_at_ms: null, frequency: "twice daily", scheduled_time: "08:00" },
      "Asia/Kolkata",
      fromUtc,
    );
    expect(twiceSlots.length).toBeGreaterThanOrEqual(2);
    const first = getLocalParts(twiceSlots[0]!, "Asia/Kolkata");
    const second = getLocalParts(twiceSlots[1]!, "Asia/Kolkata");
    expect(first.hour).toBe(8);
    expect(second.hour).toBe(20);

    const prnSlots = upcomingMedicineSlotsUtc(
      { is_active: 1, deleted_at_ms: null, frequency: "as needed", scheduled_time: "08:00" },
      "Asia/Kolkata",
      fromUtc,
    );
    expect(prnSlots).toEqual([]);
  });

  it("shifts hydration checkpoints out of meal pauses and scales expected intake", () => {
    const morningUtc = localWallClockToUtcMs(2026, 12, 21, 7, 0, "Asia/Kolkata");
    const cps = nextHydrationCheckpointsUtc(istProfile, morningUtc);
    expect(cps.length).toBeGreaterThanOrEqual(2);
    const firstCp = getLocalParts(cps[0]!, "Asia/Kolkata");
    const secondCp = getLocalParts(cps[1]!, "Asia/Kolkata");
    // Midpoint 15:00 (outside 12:30-13:45 lunch pause); evening 21:00 (outside 19:30-20:45 dinner pause)
    expect(firstCp.hour).toBe(15);
    expect(secondCp.hour).toBe(21);

    const halfExpected = expectedWaterIntakeAtMinute(istProfile, 15 * 60);
    expect(halfExpected).toBeGreaterThan(1000);
    expect(halfExpected).toBeLessThan(2000);
  });
});
