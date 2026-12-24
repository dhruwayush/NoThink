// The parking lot. Nothing typed here is stored or sent.
const bays = document.getElementById('bays');
const calm = document.getElementById('calm');
const line = document.getElementById('line');

const el = (tag, props = {}, ...children) => {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children);
  return node;
};

function fill(bay, question, answers, isNew = false) {
  const face = (text) => el('span', { className: text.length > 22 ? 'face long' : 'face', textContent: text });
  const back = face(answers[0]);
  const slip = el('button', { type: 'button', className: isNew ? 'slip new' : 'slip' }, el('span', {}, face(question), back));
  const other = el('button', { type: 'button', className: 'else', textContent: 'Something else', hidden: true });
  const spoken = () => slip.setAttribute('aria-label', slip.getAttribute('aria-expanded') === 'true' ? `${question} ${answers[0]}` : question);
  slip.setAttribute('aria-expanded', 'false');
  spoken();

  slip.addEventListener('click', () => {
    const open = slip.getAttribute('aria-expanded') !== 'true';
    slip.setAttribute('aria-expanded', String(open));
    other.hidden = !open || answers.length < 2;
    spoken();
    talk(open ? `${question} ${answers[0]}.` : '');
  });
  other.addEventListener('click', () => {
    answers.push(answers.shift());
    back.textContent = answers[0];
    back.className = face(answers[0]).className;
    spoken();
    calm.textContent = 'You always pick.';
  });
  bay.replaceChildren(slip, other);
}

/** What a calm friend would say at this point. */
function talk(latest) {
  const slips = [...bays.querySelectorAll('.slip')];
  const open = slips.filter((s) => s.getAttribute('aria-expanded') === 'true').length;
  calm.textContent = open === slips.length ? 'All decided. Go enjoy your day.'
    : open > 2 ? 'That was quick.'
    : open > 0 ? 'Pick one and move on.'
    : 'You don’t need to find the perfect answer.';
}

for (const bay of bays.querySelectorAll('[data-q]')) fill(bay, bay.dataset.q, bay.dataset.a.split('|'));

document.getElementById('park').addEventListener('submit', (event) => {
  event.preventDefault();
  const [, question, answer] = line.value.match(/^\s*(.+?)\s*(?:=|\bis\b)\s*(.+?)\s*$/i) ?? [];
  if (!question) {
    calm.textContent = 'Write it as a question and an answer, like “gym day = legs”.';
    line.focus();
    return;
  }
  const answers = answer.split(/\s+or\s+/i).map((a) => a.trim()).filter(Boolean).map((a) => a[0].toUpperCase() + a.slice(1));
  const bay = event.target.closest('li');
  bay.classList.remove('yours');
  fill(bay, question[0].toUpperCase() + question.slice(1), answers, true);
  bay.querySelector('.slip').focus();
  calm.textContent = 'Parked until you leave this page. The app keeps it.';
});
