import { test } from 'node:test';
import assert from 'node:assert/strict';
import { moonBands } from '../src/model.js';
import { renderTideChart, moonSvg } from '../src/chart.js';
const time = hour => new Date(Date.UTC(2026, 8, 24, hour));
const event = (hour, kind) => ({time: time(hour), kind});

test('moon rail clips an overnight rise/set pair at both chart edges', () => {
  const events = [event(-2, 'moonrise'), event(6, 'moonset'), event(22, 'moonrise'), event(30, 'moonset')];
  assert.deepEqual(moonBands(events, time(0), time(24)), [
    {from: time(0), to: time(6)}, {from: time(22), to: time(24)},
  ]);
});
test('moon rail never connects a set to the following rise', () => {
  assert.deepEqual(moonBands([event(6, 'moonset'), event(22, 'moonrise')], time(8), time(20)), []);
});
test('a window without crossings uses the initial horizon state', () => {
  assert.deepEqual(moonBands([], time(0), time(24), true), [{from: time(0), to: time(24)}]);
  assert.deepEqual(moonBands([], time(0), time(24), false), []);
});
test('moon chart uses phase discs and connecting line, without sun glyphs', () => {
  const container = {innerHTML: '', clientWidth: 300};
  renderTideChart(container, {
    start: time(0), end: time(24), now: time(12), nights: [],
    curve: [{time: time(0), height: 0}, {time: time(12), height: 1}, {time: time(24), height: 0}],
    extremes: [], sun: [event(6, 'sunrise')], moon: [event(8, 'moonrise'), event(20, 'moonset')],
    moonUp: [{from: time(8), to: time(20)}],
  }, {hover: false});
  assert.match(container.innerHTML, /class="c-moon-up"/);
  assert.equal((container.innerHTML.match(/class="moon-lit"/g) || []).length, 2);
  assert.doesNotMatch(container.innerHTML, /#i-(sunrise|sunset|moonrise|moonset)/);
  assert.notEqual(moonSvg(0.25), moonSvg(0.75));
});
