import { test } from 'node:test';
import assert from 'node:assert/strict';
import { renderTideChart } from '../src/chart.js';

const time = hour => new Date(Date.UTC(2026, 10, 30, hour));
function chart(low, high, compact = false) {
  const container = { innerHTML: '', clientWidth: 600 };
  renderTideChart(container, {
    start: time(0), end: time(24), now: time(12),
    curve: [{time: time(0), height: low}, {time: time(12), height: 2}, {time: time(24), height: high}],
    extremes: [], nights: [], moon: [], moonUp: [],
  }, {width: 600, height: 300, hover: false, compact});
  return container.innerHTML;
}

test('tide height and grid stay in the same positions across daily ranges', () => {
  for (const compact of [false, true]) {
    const mild = chart(1, 3, compact), spring = chart(-2.050, 6.641, compact);
    const grid = svg => [...svg.matchAll(/<line class="c-grid"[^>]+>/g)].map(m => m[0]);
    const now = svg => svg.match(/<circle class="c-now-dot"[^>]+>/)[0];
    assert.deepEqual(grid(mild), grid(spring));
    assert.equal(now(mild), now(spring));
    assert.match(spring, />-2(?: ft)?<\/text>/);
    assert.match(spring, />8<\/text>/);
  }
});
