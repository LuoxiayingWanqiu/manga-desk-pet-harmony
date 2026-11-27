import { guessEmotion } from './Lines';

// 8 张表情图对应的标签，顺序与文件名一致。
export const EMOTION_LABELS: string[] = ['开心', '害羞', '喜欢', '可爱', '呼喊', '严肃', '冷淡', '沉思'];

export interface EmotionResult {
  text: string;
  emotion: string;
}

const TAG_PATTERN: RegExp = /【表情[:：]\s*([^】]*)】/;
const TAG_PATTERN_ALT: RegExp = /\[表情[:：]\s*([^\]]*)\]/;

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
