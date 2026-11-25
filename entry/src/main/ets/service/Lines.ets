const EMOTION_WORDS: Record<string, string[]> = {
  'shy': ['害羞', '脸红', '别说了', '讨厌啦', '才不是'],
  'smile': ['哈哈', '好呀', '当然', '笑', '嘿', '太好了'],
  'sleepy': ['困', '睡', '晚安', '半夜', '熬夜'],
  'sad': ['抱歉', '唉', '难过', '对不起', '哭'],
  'surprised': ['欸', '诶', '真的吗', '居然', '什么'],
  'think': ['我想想', '也许', '或许', '让我想']
};

const EMOTION_ORDER: string[] = ['shy', 'smile', 'sleepy', 'sad', 'surprised', 'think'];

const LOCAL_GREET: string[] = ['你来啦。', '今天想聊点什么？', '我刚翻了一页。'];
const LOCAL_TIRED: string[] = [
  '先坐下吧，别站着硬撑。',
  '累了就靠一会儿，我不吵你。',
  '把最烦的那件说出来，我听着。'
];
const LOCAL_HAPPY: string[] = ['听着不错。', '那就好，我替你高兴。', '嗯，今天可以。赞成。'];
const LOCAL_SILENT: string[] = ['……', '我在。', '不说也行。'];
const LOCAL_DEFAULT: string[] = ['嗯，然后呢？', '我记着了。', '这个我懂。', '你先说，我不急。'];

const INNER_LINES: Record<string, string[]> = {
  'tired': [
    '（他今天声音有点低。……我没问出口。）',
    '（说“别硬撑”的时候，其实是我自己想听人这么说。）'
  ],
  'happy': [
    '（他笑了一下。我看见了，但没敢跟着笑。）',
    '（这种时候，我总不知道该接什么话。）'
  ],
  'silent': ['（……安静一会儿也好。我先不要说话。）', '（他大概在忙。我就站在这儿。）'],
  'think': ['（刚才那句是不是说得太直了。）', '（要不要补一句？算了，补了更奇怪。）'],
  'sad': ['（他好像不太高兴。是我说的哪句吗。）', '（想道歉，又不知道在为什么道歉。）'],
  'shy': ['（别看我这么久……我不知道该摆什么表情。）'],
  'sleepy': ['（困。但他还在说话，再撑一会儿。）'],
  'surprised': ['（欸，他居然记得这件事。）', '（我以为没人会注意到的。）'],
  'smile': ['（今天说得比平时多。奇怪，不觉得累。）', '（下次他再来，我要不要先开口。）'],
  'neutral': ['（刚才那句话，他听懂了吗。）', '（……我又把话咽回去了。）']
};

const REMEMBER_MARKS: string[] = ['我叫', '我是', '我在', '我住', '我喜欢', '我讨厌', '明天', '记得', '生日'];

function pick(lines: string[]): string {
  if (lines.length === 0) {
    return '……';
  }
  const index = Math.floor(Math.random() * lines.length);
  return lines[index];
}

export function localReply(userText: string): string {
  const text = userText ?? '';
  if (text.indexOf('累') >= 0 || text.indexOf('烦') >= 0 || text.indexOf('崩') >= 0 ||
    text.indexOf('难受') >= 0 || text.indexOf('加班') >= 0 || text.indexOf('考试') >= 0 ||
    text.indexOf('赶') >= 0) {
    return pick(LOCAL_TIRED);
  }
  if (text.indexOf('好耶') >= 0 || text.indexOf('成了') >= 0 || text.indexOf('通过') >= 0 ||
    text.indexOf('开心') >= 0 || text.indexOf('顺利') >= 0) {
    return pick(LOCAL_HAPPY);
  }
  if (text.trim().length <= 2) {
    return pick(LOCAL_SILENT);
  }
  if (text.indexOf('你好') >= 0 || text.indexOf('在吗') >= 0 || text.indexOf('在不在') >= 0 ||
    text.toLowerCase().indexOf('hi') >= 0) {
    return pick(LOCAL_GREET);
  }
  return pick(LOCAL_DEFAULT);
}

export function guessEmotion(text: string): string {
  for (let i = 0; i < EMOTION_ORDER.length; i++) {
    const key = EMOTION_ORDER[i];
    const words = EMOTION_WORDS[key];
    for (let j = 0; j < words.length; j++) {
      if (text.indexOf(words[j]) >= 0) {
        return key;
      }
    }
  }
  if (text.endsWith('？') || text.endsWith('?')) {
    return 'surprised';
  }
  return 'smile';
}

export function innerThought(emotion: string): string {
  const pool = INNER_LINES[emotion] ?? INNER_LINES['neutral'];
  return pick(pool);
}

export function shouldRemember(text: string): boolean {
  if (text.length < 4 || text.length > 60) {
    return false;
  }
  for (let i = 0; i < REMEMBER_MARKS.length; i++) {
    if (text.indexOf(REMEMBER_MARKS[i]) >= 0) {
      return true;
    }
  }
  return false;
}
