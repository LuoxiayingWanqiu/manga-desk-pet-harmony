// 解析模型回复里的三个推荐选项：
// 【选项1：…】 它喜欢的说法
// 【选项2：…】 中等的说法
// 【选项3：…】 它不喜欢的说法
// 兼容没有方括号、冒号全角/半角、选项与序号之间有空格、以及「一二三」写法。
export interface ChoiceResult {
  text: string;
  choices: string[];
}

const OPT1: RegExp = /【?\s*选项\s*[1一]\s*[:：]\s*([^】\n]*)(?:】|\n|$)/;
const OPT2: RegExp = /【?\s*选项\s*[2二]\s*[:：]\s*([^】\n]*)(?:】|\n|$)/;
const OPT3: RegExp = /【?\s*选项\s*[3三]\s*[:：]\s*([^】\n]*)(?:】|\n|$)/;

function clean(raw: string): string {
  let value = raw.trim();
  value = value.replace(/^[“”"'「」『』]+/, '');
  value = value.replace(/[“”"'「」『』]+$/, '');
  return value.trim();
}

export function splitChoices(raw: string): ChoiceResult {
  const source = raw ?? '';
  const patterns: RegExp[] = [OPT1, OPT2, OPT3];
  const choices: string[] = [];
  for (let i = 0; i < patterns.length; i++) {
    const match = patterns[i].exec(source);
    choices.push(match !== null && match.length > 1 ? clean(match[1]) : '');
  }
  let rest = source.replace(OPT1, '').replace(OPT2, '').replace(OPT3, '');
  const result: ChoiceResult = {
    text: rest.trim(),
    choices: choices
  };
  return result;
}
