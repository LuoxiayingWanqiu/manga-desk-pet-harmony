import {
  PetConfig,
  ReminderHit,
  ReminderPollResult,
  ReminderState
} from '../model/PetModels';

const QUIET_START: number = 23 * 60 + 30;
const QUIET_END: number = 8 * 60 + 30;
const DAILY_CAP: number = 8;
const WARMUP: number = 120000;
const PENDING_TIMEOUT: number = 8 * 60000;

const REMINDER_LINES: Record<string, string[]> = {
  'water': [
    '我倒了杯水，你也来一口？',
    '杯子空了吧，去接一杯。',
    '喝口水。顺便把肩膀放下来。'
  ],
  'meal': [
    '到饭点了。先吃饭，别拖。',
    '该吃饭了。凉的也行，别不吃。'
  ],
  'sit': [
    '坐挺久了，站起来走两步？',
    '肩膀是不是又耸起来了。起来晃晃。'
  ],
  'sleep': [
    '很晚了。今天到这儿吧。',
    '该睡了。明天再弄。'
  ],
  'comfort': [
    '今天辛苦了。要说说吗？',
    '还在忙？我在这儿，不着急。'
  ]
};

function emptyMap(): Record<string, number> {
  const map: Record<string, number> = {};
  return map;
}

function dayKey(now: Date): string {
  const month = now.getMonth() + 1;
  const day = now.getDate();
  return now.getFullYear().toString() + '-' + month.toString() + '-' + day.toString();
}

function getNum(map: Record<string, number>, key: string): number {
  return map[key] ?? 0;
}

function pickLine(key: string): string {
  const lines = REMINDER_LINES[key] ?? ['嗯。'];
  const index = Math.floor(Math.random() * lines.length);
  return lines[index];
}

function noHit(changed: boolean): ReminderPollResult {
  const result: ReminderPollResult = {
    hit: undefined,
    changed: changed
  };
  return result;
}

function makeHit(key: string, text: string): ReminderPollResult {
  const hit: ReminderHit = {
    key: key,
    text: text
  };
  const result: ReminderPollResult = {
    hit: hit,
    changed: true
  };
  return result;
}

export class ReminderService {
  private static ensureDay(state: ReminderState, now: Date): void {
    const today = dayKey(now);
    if (state.day === today) {
      return;
    }
    state.day = today;
    state.count = emptyMap();
    state.ignored = emptyMap();
    state.total = 0;
    state.pendingKey = '';
    state.pendingTs = 0;
    state.pendingText = '';
  }

  private static last(state: ReminderState, key: string): number {
    return state.last[key] ?? 0;
  }

  private static ignored(state: ReminderState, key: string): number {
    return getNum(state.ignored, key);
  }

  private static count(state: ReminderState, key: string): number {
    return getNum(state.count, key);
  }

  private static cool(state: ReminderState, key: string, base: number): number {
    return ReminderService.ignored(state, key) >= 1 ? base * 2 : base;
  }

  private static pickMeal(state: ReminderState, nowMs: number, minutes: number): string {
    const lunch = minutes >= 11 * 60 + 30 && minutes < 13 * 60;
    const dinner = minutes >= 17 * 60 + 30 && minutes < 19 * 60 + 30;
    if (!lunch && !dinner) {
      return '';
    }
    if (ReminderService.count(state, 'meal') >= 2) {
      return '';
    }
    const gap = ReminderService.cool(state, 'meal', 3 * 3600 * 1000);
    if (nowMs - ReminderService.last(state, 'meal') < gap) {
      return '';
    }
    return 'meal';
  }

  private static pickWater(state: ReminderState, nowMs: number, startedAt: number,
    minutes: number): string {
    if (minutes < 9 * 60 || minutes >= 21 * 60) {
      return '';
    }
    if (ReminderService.count(state, 'water') >= 3) {
      return '';
    }
    const base = Math.max(startedAt, ReminderService.last(state, 'water'));
    const gap = ReminderService.cool(state, 'water', 150 * 60000);
    if (nowMs - base < gap) {
      return '';
    }
    return 'water';
  }

  private static pickSit(state: ReminderState, nowMs: number, lastActive: number,
    minutes: number): string {
    if (minutes < 9 * 60 || minutes >= 21 * 60) {
      return '';
    }
    if (nowMs - lastActive < 50 * 60000) {
      return '';
    }
    if (ReminderService.count(state, 'sit') >= 2) {
      return '';
    }
    const gap = ReminderService.cool(state, 'sit', 90 * 60000);
    if (nowMs - ReminderService.last(state, 'sit') < gap) {
      return '';
    }
    return 'sit';
  }

  private static pickSleep(state: ReminderState, minutes: number): string {
    if (minutes < 23 * 60 + 10 || minutes >= QUIET_START) {
      return '';
    }
    if (ReminderService.count(state, 'sleep') >= 1) {
      return '';
    }
    return 'sleep';
  }

  private static pickComfort(state: ReminderState, nowMs: number, lastActive: number,
    minutes: number): string {
    if (minutes < 22 * 60 || minutes >= 23 * 60 + 10) {
      return '';
    }
    if (nowMs - lastActive < 90 * 60000) {
      return '';
    }
    if (ReminderService.count(state, 'comfort') >= 1) {
      return '';
    }
    const gap = ReminderService.cool(state, 'comfort', 4 * 3600 * 1000);
    if (nowMs - ReminderService.last(state, 'comfort') < gap) {
      return '';
    }
    return 'comfort';
  }

  static poll(config: PetConfig, state: ReminderState, lastActive: number,
    startedAt: number, nowMs: number): ReminderPollResult {
    if (!config.remindOn) {
      return noHit(false);
    }
    const now = new Date(nowMs);
    const beforeDay = state.day;
    ReminderService.ensureDay(state, now);
    let changed = state.day !== beforeDay;

    if (nowMs - startedAt < WARMUP) {
      return noHit(changed);
    }
    const minutes = now.getHours() * 60 + now.getMinutes();
    if (minutes >= QUIET_START || minutes < QUIET_END) {
      return noHit(changed);
    }
    if (state.total >= DAILY_CAP) {
      return noHit(changed);
    }

    if (state.pendingKey.length > 0 && nowMs - state.pendingTs > PENDING_TIMEOUT) {
      const key = state.pendingKey;
      state.ignored[key] = ReminderService.ignored(state, key) + 1;
      state.pendingKey = '';
      state.pendingTs = 0;
      state.pendingText = '';
      changed = true;
    }
    if (state.pendingKey.length > 0) {
      return noHit(changed);
    }

    const order: string[] = ['meal', 'water', 'sit', 'sleep', 'comfort'];
    for (let i = 0; i < order.length; i++) {
      const key = order[i];
      if (ReminderService.ignored(state, key) >= 3) {
        continue;
      }
      let hitKey = '';
      if (key === 'meal') {
        hitKey = ReminderService.pickMeal(state, nowMs, minutes);
      } else if (key === 'water') {
        hitKey = ReminderService.pickWater(state, nowMs, startedAt, minutes);
      } else if (key === 'sit') {
        hitKey = ReminderService.pickSit(state, nowMs, lastActive, minutes);
      } else if (key === 'sleep') {
        hitKey = ReminderService.pickSleep(state, minutes);
      } else {
        hitKey = ReminderService.pickComfort(state, nowMs, lastActive, minutes);
      }
      if (hitKey.length === 0) {
        continue;
      }
      const text = pickLine(hitKey);
      state.last[hitKey] = nowMs;
      state.count[hitKey] = ReminderService.count(state, hitKey) + 1;
      state.total += 1;
      state.pendingKey = hitKey;
      state.pendingTs = nowMs;
      state.pendingText = text;
      return makeHit(hitKey, text);
    }
    return noHit(changed);
  }

  static ack(state: ReminderState, key: string): void {
    if (state.pendingKey.length === 0) {
      return;
    }
    if (key.length > 0 && state.pendingKey !== key) {
      return;
    }
    state.ignored[state.pendingKey] = 0;
    state.pendingKey = '';
    state.pendingTs = 0;
    state.pendingText = '';
  }
}
