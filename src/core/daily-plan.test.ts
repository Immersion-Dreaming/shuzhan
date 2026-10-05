import { describe, expect, it } from "vitest";
import {
  createDailyRecord,
  defaultPlanTimes,
  dueTasks,
  rollDailyRecord,
} from "./daily-plan";
const at = (day: number, hour: number) =>
  new Date(2026, 9, day, hour).getTime();
describe("daily plans", () => {
  it("rolls over at midnight while preserving yesterday for history", () => {
    const yesterday = createDailyRecord(at(5, 23));
    yesterday.gaze = 4;
    yesterday.tasks[0].completed = true;
    expect(rollDailyRecord(yesterday, at(5, 23), defaultPlanTimes)).toBe(
      yesterday,
    );
    const today = rollDailyRecord(yesterday, at(6, 0), defaultPlanTimes);
    expect(today.date).toBe("2026-10-6");
    expect(today.gaze).toBe(0);
    expect(today.tasks.every((task) => !task.completed && !task.prompted)).toBe(
      true,
    );
    expect(yesterday.gaze).toBe(4);
    expect(yesterday.tasks[0].completed).toBe(true);
  });
  it("has two independent heel and pelvic tasks and one wrist task", () => {
    const record = createDailyRecord(at(5, 8));
    expect(record.tasks.filter((task) => task.kind === "heel")).toHaveLength(2);
    expect(record.tasks.filter((task) => task.kind === "pelvic")).toHaveLength(
      2,
    );
    expect(record.tasks.filter((task) => task.kind === "wrist")).toHaveLength(
      1,
    );
  });
  it("waits for working time and does not repeat prompted tasks", () => {
    const record = createDailyRecord(at(5, 8));
    expect(dueTasks(record, at(5, 11), 0)).toEqual([]);
    const tasks = dueTasks(record, at(5, 11), 120_000);
    expect(tasks).toHaveLength(2);
    tasks.forEach((task) => {
      task.prompted = true;
    });
    expect(dueTasks(record, at(5, 11), 120_000)).toEqual([]);
    tasks[1].snoozeUntil = at(5, 12);
    expect(
      dueTasks(record, at(5, 12), 120_000).map((task) => task.kind),
    ).toEqual(["pelvic"]);
  });
  it("preserves completed tasks across reload and ignores yesterday", () => {
    const record = createDailyRecord(at(5, 8));
    record.tasks[0].completed = true;
    const restored = JSON.parse(JSON.stringify(record));
    expect(
      dueTasks(restored, at(5, 11), 120_000).map((task) => task.kind),
    ).toEqual(["pelvic"]);
    expect(dueTasks(restored, at(6, 11), 120_000)).toEqual([]);
    expect(
      createDailyRecord(at(6, 11)).tasks.every((task) => !task.completed),
    ).toBe(true);
  });
  it("shows only one group when several tasks were missed, and respects skipping", () => {
    const record = createDailyRecord(at(5, 8));
    const first = dueTasks(record, at(5, 18), 120_000);
    expect(first.map((task) => task.id)).toEqual([
      "morning-heel",
      "morning-pelvic",
    ]);
    first.forEach((task) => {
      task.skipped = true;
    });
    expect(dueTasks(record, at(5, 18), 120_000).map((task) => task.id)).toEqual(
      ["afternoon-heel", "afternoon-pelvic"],
    );
  });
  it("keeps wrist available when activity reminders are disabled", () => {
    const record = createDailyRecord(at(5, 8));
    record.tasks = record.tasks.filter((task) => task.kind === "wrist");
    expect(dueTasks(record, at(5, 18), 120_000).map((task) => task.id)).toEqual(
      ["wrist"],
    );
  });
  it("keeps morning and afternoon separate even with identical times", () => {
    const record = createDailyRecord(at(5, 8), {
      morning: "10:30",
      afternoon: "10:30",
      wrist: "10:30",
    });
    expect(dueTasks(record, at(5, 11), 120_000).map((task) => task.id)).toEqual(
      ["morning-heel", "morning-pelvic"],
    );
  });
});
