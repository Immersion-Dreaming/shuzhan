export type TaskKind = "heel" | "pelvic" | "wrist";
export type DailyTask = {
  id: string;
  kind: TaskKind;
  time: string;
  completed: boolean;
  skipped: boolean;
  prompted: boolean;
  snoozeUntil: number | null;
};
export type DailyRecord = {
  date: string;
  gaze: number;
  movement: number;
  exercise: number;
  tasks: DailyTask[];
};
export type PlanTimes = { morning: string; afternoon: string; wrist: string };
export const defaultPlanTimes: PlanTimes = {
  morning: "10:30",
  afternoon: "15:30",
  wrist: "16:30",
};
export const taskLabels: Record<TaskKind, string> = {
  heel: "提踵",
  pelvic: "提肛",
  wrist: "手腕护理",
};
export function dateKey(at = Date.now()) {
  const date = new Date(at);
  return `${date.getFullYear()}-${date.getMonth() + 1}-${date.getDate()}`;
}
export function createDailyRecord(
  at: number,
  times: PlanTimes = defaultPlanTimes,
): DailyRecord {
  const tasks: DailyTask[] = [];
  for (const slot of ["morning", "afternoon"] as const) {
    for (const kind of ["heel", "pelvic"] as const)
      tasks.push({
        id: `${slot}-${kind}`,
        kind,
        time: times[slot],
        completed: false,
        skipped: false,
        prompted: false,
        snoozeUntil: null,
      });
  }
  tasks.push({
    id: "wrist",
    kind: "wrist",
    time: times.wrist,
    completed: false,
    skipped: false,
    prompted: false,
    snoozeUntil: null,
  });
  return { date: dateKey(at), gaze: 0, movement: 0, exercise: 0, tasks };
}
export function rollDailyRecord(
  record: DailyRecord,
  at: number,
  times: PlanTimes,
) {
  return record.date === dateKey(at) ? record : createDailyRecord(at, times);
}
export function dueTasks(
  record: DailyRecord,
  at: number,
  workingMs: number,
): DailyTask[] {
  if (record.date !== dateKey(at) || workingMs < 2 * 60_000) return [];
  const date = new Date(at);
  const minutes = date.getHours() * 60 + date.getMinutes();
  const due = record.tasks.filter((task) => {
    const [hours, mins] = task.time.split(":").map(Number);
    return (
      !task.completed &&
      !task.skipped &&
      (task.snoozeUntil !== null
        ? at >= task.snoozeUntil
        : !task.prompted && minutes >= hours * 60 + mins)
    );
  });
  const first = due[0];
  return first
    ? due.filter((task) => task.id.split("-")[0] === first.id.split("-")[0])
    : [];
}
