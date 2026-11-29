import { guessEmotion } from './Lines';

// 8 张表情图对应的标签，顺序与文件名一致。
export const EMOTION_LABELS: string[] = ['开心', '害羞', '喜欢', '可爱', '呼喊', '严肃', '冷淡', '沉思'];

export interface EmotionResult {
  text: string;
  emotion: string;
}

const TAG_PATTERN: RegExp = /【表情[:：]\s*([^】]*)】/;
const TAG_PATTERN_ALT: RegExp = /\[表情[:：]\s*([^\]]*)\]/;
const INNER_PATTERN: RegExp = /【内心[:：]\s*([^】]*)】/;
const INNER_PATTERN_ALT: RegExp = /\[内心[:：]\s*([^\]]*)\]/;

const TITLE_PATTERN: RegExp = /【标题[:：]\s*([^】]*)】/;
const TITLE_PATTERN_ALT: RegExp = /\[标题[:：]\s*([^\]]*)\]/;

export interface TitleResult {
  text: string;
  title: string;
}

// 从模型回复里拆出「【标题：X】」，返回去掉标签后的正文。
export function splitTitle(text: string): TitleResult {
  const source = text ?? '';
  let title = '';
  let rest = source;
  const first = TITLE_PATTERN.exec(source);
  if (first !== null && first.length > 1) {
    title = first[1].trim();
    rest = source.replace(TITLE_PATTERN, '');
  } else {
    const second = TITLE_PATTERN_ALT.exec(source);
    if (second !== null && second.length > 1) {
      title = second[1].trim();
      rest = source.replace(TITLE_PATTERN_ALT, '');
    }
  }
  // 标题里可能带书名号或引号，统一去掉
  title = title.replace(/[《》「」“”"']/g, '');
  if (title.length > 16) {
    title = title.substring(0, 16);
  }
  const result: TitleResult = {
    text: rest.trim(),
    title: title
  };
  return result;
}

export interface InnerResult {
  text: string;
  inner: string;
}

// 从模型回复里拆出「【内心：X】」，返回去掉标签后的正文。
export function splitInner(text: string): InnerResult {
  const source = text ?? '';
  let inner = '';
  let rest = source;
  const first = INNER_PATTERN.exec(source);
  if (first !== null && first.length > 1) {
    inner = first[1].trim();
    rest = source.replace(INNER_PATTERN, '');
  } else {
    const second = INNER_PATTERN_ALT.exec(source);
    if (second !== null && second.length > 1) {
      inner = second[1].trim();
      rest = source.replace(INNER_PATTERN_ALT, '');
    }
  }
  const result: InnerResult = {
    text: rest.trim(),
    inner: inner
  };
  return result;
}

function normalizeLabel(raw: string): string {
  const value = raw.trim();
  for (let i = 0; i < EMOTION_LABELS.length; i++) {
    if (EMOTION_LABELS[i] === value) {
      return value;
    }
  }
  return '';
}

// 从模型回复里拆出「【表情：X】」标签，返回去掉标签后的正文。
export function splitEmotion(text: string): EmotionResult {
  const source = text ?? '';
  let label = '';
  let rest = source;
  const first = TAG_PATTERN.exec(source);
  if (first !== null && first.length > 1) {
    label = normalizeLabel(first[1]);
    rest = source.replace(TAG_PATTERN, '');
  } else {
    const second = TAG_PATTERN_ALT.exec(source);
    if (second !== null && second.length > 1) {
      label = normalizeLabel(second[1]);
      rest = source.replace(TAG_PATTERN_ALT, '');
    }
  }
  const result: EmotionResult = {
    text: rest.trim(),
    emotion: label
  };
  return result;
}

// 中文表情标签 → 表情图资源，漫画页、桌面卡片、设置预览共用
export function emotionImage(label: string): Resource {
  if (label === '开心') {
    return $r('app.media.happy');
  }
  if (label === '害羞') {
    return $r('app.media.shy');
  }
  if (label === '喜欢') {
    return $r('app.media.like');
  }
  if (label === '可爱') {
    return $r('app.media.cute');
  }
  if (label === '呼喊') {
    return $r('app.media.shout');
  }
  if (label === '严肃') {
    return $r('app.media.serious');
  }
  if (label === '沉思') {
    return $r('app.media.think');
  }
  return $r('app.media.cold');
}

function labelFromKey(key: string): string {
  if (key === 'shy') {
    return '害羞';
  }
  if (key === 'smile') {
    return '开心';
  }
  if (key === 'surprised') {
    return '呼喊';
  }
  if (key === 'sleepy') {
    return '沉思';
  }
  if (key === 'sad') {
    return '冷淡';
  }
  if (key === 'think') {
    return '沉思';
  }
  return '冷淡';
}

// 模型给了合法标签就用标签，否则按回复文字猜一个，保证总有图可显示。
export function resolveEmotion(text: string, label: string): string {
  const direct = normalizeLabel(label);
  if (direct.length > 0) {
    return direct;
  }
  return labelFromKey(guessEmotion(text));
}

// 把表情标签映射到已有的内心独白池。
export function innerKeyOf(label: string): string {
  if (label === '害羞') {
    return 'shy';
  }
  if (label === '开心' || label === '喜欢' || label === '可爱') {
    return 'smile';
  }
  if (label === '呼喊') {
    return 'surprised';
  }
  if (label === '严肃' || label === '沉思') {
    return 'think';
  }
  return 'neutral';
}

export function emotionInstruction(): string {
  return '每次回复的最后另起一行，写一个表情标签，格式是「【表情：X】」，' +
    'X 只能从 开心、害羞、喜欢、可爱、呼喊、严肃、冷淡、沉思 里选一个。' +
    '标签之外不要解释它。';
}

// 小人界面用的企鹅表情，去掉踢飞、飞踢两张，剩六张。
export const PENGUIN_LABELS: string[] = ['开心', '喜欢', '可爱', '呼喊', '冷淡', '伤心'];

const PENGUIN_PATTERN: RegExp = /【企鹅[:：]\s*([^】]*)】/;
const PENGUIN_PATTERN_ALT: RegExp = /\[企鹅[:：]\s*([^\]]*)\]/;

export interface PenguinResult {
  text: string;
  penguin: string;
}

// 从模型回复里拆出「【企鹅：X】」标签，返回去掉标签后的正文。
export function splitPenguin(text: string): PenguinResult {
  const source = text ?? '';
  let label = '';
  let rest = source;
  const first = PENGUIN_PATTERN.exec(source);
  if (first !== null && first.length > 1) {
    label = first[1].trim();
    rest = source.replace(PENGUIN_PATTERN, '');
  } else {
    const second = PENGUIN_PATTERN_ALT.exec(source);
    if (second !== null && second.length > 1) {
      label = second[1].trim();
      rest = source.replace(PENGUIN_PATTERN_ALT, '');
    }
  }
  const result: PenguinResult = {
    text: rest.trim(),
    penguin: label
  };
  return result;
}

// 标签或英文键统一转成资源键：happy/like/cute/shout/cold/sad。
function penguinKeyOfValue(raw: string): string {
  const value = raw.trim();
  if (value === '开心' || value === 'happy') {
    return 'happy';
  }
  if (value === '喜欢' || value === 'like') {
    return 'like';
  }
  if (value === '可爱' || value === 'cute') {
    return 'cute';
  }
  if (value === '呼喊' || value === 'shout') {
    return 'shout';
  }
  if (value === '伤心' || value === 'sad') {
    return 'sad';
  }
  if (value === '冷淡' || value === 'cold') {
    return 'cold';
  }
  return '';
}

// 标签合法就用标签，否则按正文关键字猜，保证总有企鹅图可显示。
export function resolvePenguin(text: string, label: string): string {
  const direct = penguinKeyOfValue(label);
  if (direct.length > 0) {
    return direct;
  }
  const content = text ?? '';
  if (content.indexOf('哭') >= 0 || content.indexOf('难过') >= 0 ||
    content.indexOf('伤心') >= 0 || content.indexOf('眼泪') >= 0) {
    return 'sad';
  }
  if (content.indexOf('笑') >= 0 || content.indexOf('哈哈') >= 0 ||
    content.indexOf('开心') >= 0 || content.indexOf('高兴') >= 0) {
    return 'happy';
  }
  if (content.indexOf('喜欢') >= 0 || content.indexOf('爱') >= 0) {
    return 'like';
  }
  if (content.indexOf('可爱') >= 0) {
    return 'cute';
  }
  if (content.indexOf('啊') >= 0 || content.indexOf('！') >= 0 ||
    content.indexOf('喊') >= 0 || content.indexOf('惊') >= 0) {
    return 'shout';
  }
  return 'cold';
}

export function penguinLabelFromKey(key: string): string {
  if (key === 'happy') {
    return '开心';
  }
  if (key === 'like') {
    return '喜欢';
  }
  if (key === 'cute') {
    return '可爱';
  }
  if (key === 'shout') {
    return '呼喊';
  }
  if (key === 'sad') {
    return '伤心';
  }
  return '冷淡';
}

export function penguinInstruction(): string {
  return '再另起一行，写一个企鹅表情标签，格式是「【企鹅：X】」，' +
    'X 只能从 开心、喜欢、可爱、呼喊、冷淡、伤心 里选一个，' +
    '它决定桌面小人显示哪张企鹅图；标签之外不要解释它。';
}
