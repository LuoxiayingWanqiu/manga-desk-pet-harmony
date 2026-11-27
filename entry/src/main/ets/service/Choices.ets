// 解析模型回复里的三个推荐选项。兼容的写法：
// 【选项1：…】/【选项1】…/【选项1】：…/选项1：…/**选项1：**…/单行连写/纯编号列表
export interface ChoiceResult {
  text: string;
  choices: string[];
}

// 全局匹配，标签可以出现在同一行的任意位置
const OPT_ALL: RegExp = /选项\s*([1一2二3三])\s*】?\s*[:：、.．]?\s*([^】\n]*)/g;
const NUM_RE: RegExp = /^[>\-*\s]*([1-3一二三])\s*[.、．)）]\s*([^】]+?)\s*】?$/;

function clean(raw: string): string {
  let value = raw.replace(/[*_`#]/g, '').trim();
  value = value.replace(/^[“”"'「」『』]+/, '');
  value = value.replace(/[“”"'「」『』]+$/, '');
  return value.trim();
}

function slotOf(label: string): number {
  if (label === '1' || label === '一') {
    return 0;
  }
  if (label === '2' || label === '二') {
    return 1;
  }
  return 2;
}

export function splitChoices(raw: string): ChoiceResult {
  const source = raw ?? '';
  const found: string[] = ['', '', ''];
  let firstIndex = -1;
  OPT_ALL.lastIndex = 0;
  let match = OPT_ALL.exec(source);
  while (match !== null) {
    if (firstIndex < 0) {
      firstIndex = match.index;
    }
    const slot = slotOf(match[1]);
    const value = clean(match[2]);
    if (value.length > 0 && found[slot].length === 0) {
      found[slot] = value;
    }
    match = OPT_ALL.exec(source);
  }

  let body = firstIndex >= 0 ? source.substring(0, firstIndex) : source;
  body = body.replace(/\*+\s*$/, '');
  body = body.replace(/[【\s]+$/, '');

  // 没找到「选项」字样时，退一步识别最后三行里的 1. / 一、 编号
  if (found[0].length === 0 && found[1].length === 0 && found[2].length === 0) {
    const lines: string[] = body.split(/\r?\n/);
    const consumed: number[] = [];
    for (let i = lines.length - 1; i >= 0 && i >= lines.length - 3; i--) {
      const line = lines[i].replace(/[*_`#]/g, '').trim();
      const num = NUM_RE.exec(line);
      if (num !== null && num.length > 2) {
        const slot = slotOf(num[1]);
        const value = clean(num[2]);
        if (value.length > 0 && found[slot].length === 0) {
          found[slot] = value;
          consumed.push(i);
        }
      }
    }
    if (consumed.length > 0) {
      const remain: string[] = [];
      for (let i = 0; i < lines.length; i++) {
        if (consumed.indexOf(i) < 0) {
          remain.push(lines[i]);
        }
      }
      body = remain.join('\n');
    }
  }

  const result: ChoiceResult = {
    text: body.trim(),
    choices: found
  };
  return result;
}
