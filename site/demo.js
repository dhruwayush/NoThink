// A small copy of the app's box. Nothing typed here is stored or sent.
const $ = (id) => document.getElementById(id);
const [ask, line, question, answer, note, other, save] =
  ['ask', 'line', 'question', 'answer', 'note', 'other', 'save'].map($);

const items = [
  { prompt: 'Lunch', answers: ['Dal', 'Rajma', 'Khichdi'], kind: 'decision' },
  { prompt: 'Gate code', answers: ['4821'], kind: 'memory' },
  { prompt: 'Movie night', answers: ['Something funny'], kind: 'decision' },
  { prompt: 'Wifi password', answers: ['mango-tree-88'], kind: 'memory' },
];

const fillers = new Set(('a an the my our what whats is are for to of do i should we have eat in on at it s'
  + ' remember tell me when where which who how').split(' '));
const words = (text) => (text.toLowerCase().match(/[\p{L}\p{M}\p{N}]+/gu) ?? []).filter((w) => !fillers.has(w));

/** Reads "lunch = dal or rajma" or "gate code is 4821", or returns null if it's a search. */
function parse(text) {
  const byEquals = text.match(/^(.+?)\s*=\s*(.+)$/);
  const isQuestion = /^(what|who|where|when|which|why|how|is|are|do|does|should|can|will)('?s)?\b/i.test(text) || text.endsWith('?');
  const parts = byEquals ?? (isQuestion ? null : text.match(/^(.+?)\s+(?:is|are)\s+(.+)$/i));
  if (!parts) return null;
  const prompt = parts[1].replace(/^(the|my|our)\s+/i, '').trim();
  if (!words(prompt).length) return null;
  const isMemory = !byEquals || /\d/.test(parts[2]) || /code|password|pin\b|number|birthday|address/i.test(prompt);
  const answers = isMemory ? [parts[2].trim()] : parts[2].split(/\s+or\s+|\s+\/\s+|\|/i).map((a) => a.trim()).filter(Boolean);
  if (!answers.length) return null;
  return { prompt: prompt[0].toUpperCase() + prompt.slice(1), answers, kind: isMemory ? 'memory' : 'decision' };
}

function find(text) {
  const wanted = words(text);
  const score = (item) => {
    const own = words(item.prompt);
    return wanted.filter((w) => own.some((o) => o.startsWith(w))).length / Math.max(wanted.length, 1);
  };
  const best = items.reduce((a, b) => (score(b) > score(a) ? b : a));
  return score(best) > 0.5 ? best : null;
}

function fit() {
  answer.style.fontSize = '';
  answer.style.whiteSpace = 'nowrap';
  const largest = parseFloat(getComputedStyle(answer).fontSize);
  const range = document.createRange();
  range.selectNodeContents(answer);
  const size = Math.min(largest, (largest * answer.parentElement.clientWidth * 0.97) / range.getBoundingClientRect().width);
  // Very long answers wrap instead of getting tiny.
  answer.style.fontSize = `${Math.max(size, 52)}px`;
  answer.style.whiteSpace = '';
}

let shown;
function show(kind, small, large, text) {
  ask.dataset.kind = kind;
  question.textContent = small;
  note.textContent = text;
  if (large !== shown) {
    shown = answer.textContent = large;
    answer.classList.remove('new');
    void answer.offsetWidth; // Restarts the animation
    answer.classList.add('new');
  }
  fit();
}

const count = (n) => ['one', 'two', 'three', 'four', 'five'][n - 1] ?? n;
function render(justSaved = false) {
  const text = line.value.trim();
  const draft = parse(text);
  const item = draft ?? find(text);
  save.hidden = !draft;
  other.hidden = !!draft || !item || item.answers.length < 2;
  for (const b of $('samples').children) b.setAttribute('aria-pressed', String(!draft && b.dataset.line === text.toLowerCase()));

  if (!text) return show('unknown', 'Nothing asked', 'Go on', 'Type a word or two, or pick one of these.');
  if (!item) return show('unknown', text, 'Not saved yet', `Type “${text} = your answer” to save it.`);
  const what = item.kind === 'memory' ? 'A memory' : 'A decision';
  show(item.kind, item.prompt, item.answers[0],
    draft ? `${what}, not saved yet.`
      : justSaved ? 'Saved until you leave this page. The app keeps it.'
      : item.answers.length > 1 ? `${what} with ${count(item.answers.length)} answers.` : `${what}.`);
}

line.addEventListener('input', () => render());
$('box').addEventListener('submit', (event) => {
  event.preventDefault();
  const draft = parse(line.value.trim());
  if (!draft) return;
  const same = items.findIndex((i) => i.prompt.toLowerCase() === draft.prompt.toLowerCase());
  if (same >= 0) items.splice(same, 1);
  items.unshift(draft);
  line.value = draft.prompt.toLowerCase();
  render(true);
});
other.addEventListener('click', () => {
  const item = find(line.value);
  item.answers.push(item.answers.shift());
  render();
});
$('samples').addEventListener('click', (event) => {
  if (!event.target.dataset.line) return;
  line.value = event.target.dataset.line;
  render();
});

render();
document.fonts.ready.then(fit);
addEventListener('resize', fit);
