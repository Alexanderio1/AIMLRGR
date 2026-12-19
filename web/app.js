'use strict';

// Интерфейс хранит ответы до обновления страницы. Правила и тексты вывода — в Prolog.
const app = document.querySelector('#app');
const surveyLink = document.querySelector('#survey-link');
const catalogLink = document.querySelector('#catalog-link');
const about = document.querySelector('#about');
document.querySelector('#help').onclick = () => about.showModal();
const icon = name => `<svg class="icon" aria-hidden="true"><use href="#${name}"/></svg>`;
const action = (id, label, cls = 'plain') => `<button id="${id}" class="${cls}">${label}</button>`;
let catalog, current, report, pending = false;
let answers = {};

async function request(url, options) {
  const response = await fetch(url, options);
  if (!response.ok) throw new Error('HTTP ' + response.status);
  return response.json();
}

async function boot() {
  try {
    catalog = await request('api/catalog');
  } catch {
    app.innerHTML = `<h1>Не удалось загрузить опрос</h1>
      <p>Проверьте, запущен ли сервер Prolog.</p>${action('retry', 'Повторить', 'primary')}`;
    document.querySelector('#retry').onclick = boot;
    return;
  }
  document.querySelector('#count').textContent = catalog.jobs.length;
  current = catalog.first;
  window.onhashchange = render;
  render();
}

function render() {
  const browsing = location.hash === '#catalog';
  surveyLink.textContent = report ? 'Результаты' : 'Подбор профессии';
  for (const link of [surveyLink, catalogLink]) link.removeAttribute('aria-current');
  (browsing ? catalogLink : surveyLink).setAttribute('aria-current', 'page');
  if (browsing) showCatalog();
  else if (report) showResult();
  else showQuestion();
  window.scrollTo(0, 0);
  app.querySelector('h1').focus({preventScroll: true});
}

function heading(title, text, controls = '') {
  return `<div class="heading"><div><h1 tabindex="-1">${title}</h1><p>${text}</p></div>
    <div class="tools">${controls}</div></div>`;
}

function restart() {
  answers = {};
  current = catalog.first;
  report = null;
  render();
}

function showQuestion() {
  const qs = catalog.questions;
  const index = qs.findIndex(q => q.key === current);
  const q = qs[index];
  const last = index === qs.length - 1;
  app.innerHTML = heading('Выбор профессии', 'Расскажите о своих интересах и способностях, чтобы получить рекомендации.',
    Object.keys(answers).length ? action('reset', icon('restart') + 'Начать заново') : '') +
    `<section class="panel survey">
      <div class="illustration ${current}">
        <img src="art/${current}.svg" alt="" width="368" height="288">
        <h2>${q.title}</h2><p>${q.hint}</p>
      </div>
      <form id="question">
        <div class="progress">Вопрос ${index + 1} из ${qs.length}
          <span aria-hidden="true">${qs.map((_, i) => `<i class="${i <= index ? 'on' : ''}"></i>`).join('')}</span>
        </div>
        <fieldset><legend>${q.text}</legend>
          ${q.options.map(o => `<label class="choice">
            <input type="radio" name="level" value="${o.value}" ${answers[q.key] === o.value ? 'checked' : ''}>
            <span><b>${o.label}</b><small>${o.hint}</small></span>
            <kbd>${o.value}</kbd>
          </label>`).join('')}
        </fieldset>
        <p role="alert" id="error"></p>
        <div class="bottom">
          <button class="plain" type="button" id="back" ${index === 0 ? 'disabled' : ''}>${icon('arrow')}Назад</button>
          <button class="primary" type="submit">${last ? 'Результаты' : 'Далее'}${icon('arrow')}</button>
        </div>
      </form>
    </section>
    <div class="shortcuts">Выбор ответа <kbd>0</kbd><kbd>1</kbd><kbd>2</kbd><span></span>Далее <kbd>Enter ↵</kbd></div>`;
  const form = document.querySelector('#question');
  const error = document.querySelector('#error');
  const reset = document.querySelector('#reset');
  if (reset) reset.onclick = restart;
  form.onchange = () => {
    answers[q.key] = Number(form.elements.level.value);
    error.textContent = '';
  };
  document.querySelector('#back').onclick = () => {
    current = qs[index - 1].key;
    render();
  };
  form.onsubmit = async event => {
    event.preventDefault();
    if (pending) return;
    if (answers[q.key] === undefined) {
      error.textContent = 'Выберите один из вариантов.';
      form.querySelector('input').focus();
      return;
    }
    pending = true;
    form.querySelector('fieldset').disabled = true;
    form.querySelector('.primary').disabled = true;
    try {
      // При возврате на предыдущий шаг восстанавливаем ответы, но не пропускаем
      // последующие вопросы, чтобы их тоже можно было исправить.
      const known = Object.fromEntries(qs.slice(0, index + 1).map(x => [x.key, answers[x.key]]));
      const reply = await request('api/consult', {
        method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(known)
      });
      if (!form.isConnected) return;
      if (reply.state === 'ask') current = reply.key;
      else report = reply;
      render();
    } catch {
      error.textContent = 'Нет ответа от сервера. Попробуйте ещё раз.';
    } finally {
      pending = false;
      form.querySelector('fieldset').disabled = false;
      form.querySelector('.primary').disabled = false;
    }
  };
}

document.addEventListener('keydown', event => {
  const form = document.querySelector('#question');
  if (!form || about.open || pending || event.altKey || event.ctrlKey || event.metaKey) return;
  if (/^[012]$/.test(event.key)) {
    event.preventDefault();
    form.querySelector(`input[value="${event.key}"]`).click();
  } else if (event.key === 'Enter' && !event.target.closest('a, button')) {
    event.preventDefault();
    form.requestSubmit();
  }
});

const statusLabels = {main: 'Основной вариант', others: 'Альтернатива', excluded: 'Вне подбора'};
function assessment(code) {
  if (!report) return null;
  for (const group of Object.keys(statusLabels)) {
    const item = report[group].find(i => i.code === code);
    if (item) return {group, steps: [...report.trace, ...item.trace]};
  }
}

function details(job, result) {
  const steps = result ? `<details class="trace"><summary>Ход вывода${icon('down')}</summary>
    <ol>${result.steps.map(step => `<li><b>${step.slice(0,2)}</b>${step.slice(5)}</li>`).join('')}</ol>
    </details>` : '';
  return `<p>${job.description}</p>
    <div class="trial">${icon('lamp')}<div><b>Практическая проба</b><p>${job.trial}</p></div></div>
    ${steps}<small class="source">O*NET-SOC ${job.code} · Математика от ${job.math} из 2</small>`;
}

function row(job) {
  const result = assessment(job.code);
  return `<details class="panel row">
    <summary><span><b>${job.title}</b><small>${job.fieldName}</small></span>
    ${result ? `<span class="tag ${result.group}">${statusLabels[result.group]}</span>` : ''}
    ${icon('down')}</summary>${details(job, result)}</details>`;
}

function showResult() {
  const getJob = item => catalog.jobs.find(j => j.code === item.code);
  const lead = report.main.map(getJob);
  const other = report.others.map(getJob);
  const summary = catalog.questions.map(q =>
    `<button class="answer" title="Изменить ответ" data-key="${q.key}">${icon('edit')}${q.title}<b>${q.options[answers[q.key]].label}</b></button>`).join('');
  app.innerHTML = heading(lead.length ? 'Ваши рекомендации' : 'Вариантов пока нет', report.advice,
    action('reset', icon('restart') + 'Заново') + action('print', icon('print') + 'Печать')) +
    `<div class="summary" aria-label="Изменить ответы">${summary}</div>
    <div class="leads">${lead.map(job => `<article class="panel">
      <span class="tag main">${icon('check')}${job.fieldName}</span>
      <h2>${job.title}</h2>${details(job, assessment(job.code))}
    </article>`).join('')}</div>
    ${!lead.length ? `<div class="panel empty">${report.trace.map(s => `<p>${s}</p>`).join('')}</div>` : ''}
    <div class="more"><h2>Другие варианты · ${other.length}</h2>
      <a href="#catalog">Проверить любую профессию ${icon('arrow')}</a></div>
    ${other.map(row).join('')}`;
  document.querySelector('#reset').onclick = restart;
  document.querySelector('#print').onclick = () => window.print();
  for (const button of app.querySelectorAll('.answer')) {
    button.onclick = () => {
      report = null;
      current = button.dataset.key;
      render();
    };
  }
}

function showCatalog() {
  const fields = new Map(catalog.jobs.map(j => [j.field, j.fieldName]));
  app.innerHTML = heading('Каталог профессий', report
    ? 'Откройте профессию, чтобы узнать, как система проверила ваш профиль.'
    : 'Посмотрите примеры задач и попробуйте себя в разных направлениях.') +
    `<div class="filters">
      <label>${icon('search')}<input type="search" aria-label="Поиск профессии" placeholder="Название или код профессии"></label>
      <select aria-label="Направление"><option value="">Все направления</option>
        ${[...fields].map(([id, name]) => `<option value="${id}">${name}</option>`).join('')}
      </select>
    </div>
    <p class="found" aria-live="polite"></p><div id="rows"></div>`;
  const search = app.querySelector('input');
  const direction = app.querySelector('select');
  const normalize = text => text.toLowerCase().replaceAll('ё', 'е').trim();
  function filter() {
    const jobs = catalog.jobs.filter(job => (!direction.value || job.field === direction.value) &&
      normalize(job.title + ' ' + job.code).includes(normalize(search.value)));
    app.querySelector('.found').textContent = jobs.length ? 'Найдено профессий: ' + jobs.length
      : 'Ничего не найдено. Попробуйте изменить запрос или направление.';
    document.querySelector('#rows').innerHTML = jobs.map(row).join('');
  }
  search.oninput = filter;
  direction.onchange = filter;
  filter();
}

// На бумаге основные рекомендации должны содержать полную трассу.
window.addEventListener('beforeprint', () => {
  for (const trace of app.querySelectorAll('article .trace:not([open])')) {
    trace.dataset.print = 'open';
    trace.open = true;
  }
});
window.addEventListener('afterprint', () => {
  for (const trace of app.querySelectorAll('[data-print]')) {
    trace.open = false;
    delete trace.dataset.print;
  }
});

boot();
