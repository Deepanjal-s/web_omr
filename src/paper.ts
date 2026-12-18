export const letters = ['A', 'B', 'C', 'D'] as const;
export type Option = typeof letters[number];
export type AnswerKey = { correct_options: Option[]; selection_mode: 'all' | 'any' };
export type QuestionMap = { question_id: string; options?: Record<Option, Option> };
export type AttemptSection = { first: number; last: number; limit: number };
export type PaperLayout = {
  template_name: string;
  updated_at?: string;
  roll_field: string;
  roll_digits: number;
  booklet_field: string | null;
  question_fields: Record<string, Record<string, QuestionMap>>;
  answer_key: Record<string, Record<string, AnswerKey>>;
  attempt_sections: AttemptSection[];
  points_correct: number;
  points_wrong: number;
  points_skipped: number;
};

export function rollKey(value: string) {
  const number = value.trim();
  return /^\d+$/.test(number) ? number.replace(/^0+(?=\d)/, '') : null;
}

export function optionLetters(value: string): Option[] {
  return [...new Set([...value.toUpperCase()].filter((letter): letter is Option => letters.includes(letter as Option)))].sort();
}

export function orderedFields(fields: Record<string, QuestionMap>) {
  return Object.entries(fields).sort(([left], [right]) => Number(left.slice(1)) - Number(right.slice(1)));
}

export function scoreSheet(layout: PaperLayout, code: string, answers: Record<string, string>) {
  const fields = orderedFields(layout.question_fields[code] ?? {});
  const sectionProgress = layout.attempt_sections.map(section => ({
    ...section,
    answered: 0,
    blanks: 0,
    totalAnswered: fields.filter(([field]) => {
      const position = Number(field.slice(1));
      return position >= section.first && position <= section.last && Boolean(answers[field]);
    }).length,
  }));
  let score = 0;
  let extra = 0;
  let doubleMarks = 0;
  for (const [field, question] of fields) {
    const key = layout.answer_key[code]?.[question.question_id];
    if (!key?.correct_options.length) return null;
    const selected = optionLetters(answers[field] ?? '').map(option => question.options?.[option] ?? option);
    const position = Number(field.slice(1));
    const section = sectionProgress.find(group => position >= group.first && position <= group.last);
    if (selected.length > 1 && key.correct_options.length === 1) doubleMarks++;
    if (!selected.length) {
      if (!section || section.blanks++ < section.limit - Math.min(section.limit, section.totalAnswered)) {
        score += layout.points_skipped;
      }
    } else if (section && ++section.answered > section.limit) {
      extra++;
    } else {
      const allValid = selected.every(option => key.correct_options.includes(option));
      const correct = allValid && (key.selection_mode === 'any' || selected.length === key.correct_options.length);
      score += correct ? layout.points_correct : layout.points_wrong;
    }
  }
  const omitted = layout.attempt_sections.reduce((total, group) => total + group.last - group.first + 1 - group.limit, 0);
  return { score, maximum: (fields.length - omitted) * layout.points_correct, extra, doubleMarks };
}
