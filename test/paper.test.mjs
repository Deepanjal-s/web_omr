import { test } from 'node:test';
import assert from 'node:assert/strict';
import { rollKey, scoreSheet } from '../src/paper.ts';

const layout = {
  points_correct: 3, points_wrong: -1, points_skipped: 0, attempt_sections: [],
  question_fields: { B: { q1: { question_id: 'alpha' },
    q2: { question_id: 'beta', options: { A: 'C', B: 'A', C: 'D', D: 'B' } } } },
  answer_key: { B: {
    alpha: { correct_options: ['A', 'C'], selection_mode: 'all' },
    beta: { correct_options: ['A', 'C'], selection_mode: 'any' },
  } },
};

test('roll numbers retain their text width without losing significant digits', () => {
  assert.equal(rollKey('0012'), '12');
  assert.equal(rollKey('9999999999'), '9999999999');
  assert.equal(rollKey('0000'), '0');
  assert.equal(rollKey(''), null);
  assert.equal(rollKey('12A'), null);
});

test('paper preview follows the booklet option order and the all/any key', () => {
  assert.deepEqual(scoreSheet(layout, 'B', { q1: 'AC', q2: 'A' }), { score: 6, maximum: 6, extra: 0, doubleMarks: 0 });
  assert.equal(scoreSheet(layout, 'B', { q1: 'AC', q2: 'AB' }).score, 6);
  assert.equal(scoreSheet(layout, 'B', { q1: 'A', q2: 'AC' }).score, -2);
  assert.equal(scoreSheet(layout, 'B', { q1: 'ACD', q2: '' }).score, -1);
});

test('attempt limits count in printed order and leave unused questions unpenalized', () => {
  const limited = { ...layout, points_skipped: -1, attempt_sections: [{ first: 1, last: 2, limit: 1 }] };
  assert.deepEqual(scoreSheet(limited, 'B', { q1: 'AC', q2: 'A' }), { score: 3, maximum: 3, extra: 1, doubleMarks: 0 });
  assert.equal(scoreSheet(limited, 'B', { q1: '', q2: 'A' }).score, 3);
  assert.equal(scoreSheet(limited, 'B', { q1: '', q2: '' }).score, -1);
});
