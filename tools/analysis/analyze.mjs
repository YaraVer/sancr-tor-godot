import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import {
  cronbachAlpha,
  holm,
  logisticFit,
  powerSimulation,
  spearman,
  standardize,
} from "./stats.mjs";

const HYPOTHESES = [
  { name: "AV", code: "AV", situations: ["E3", "E4", "E8", "E10"], subscale: "distress" },
  { name: "PS", code: "PS", situations: ["E1", "E2", "E3", "E4", "E6", "E10"], subscale: "coping" },
];

function readJson(path) {
  return JSON.parse(readFileSync(path, "utf8"));
}

function readRecords(folder) {
  const dir = resolve(folder);
  return readdirSync(dir)
    .filter((name) => name.endsWith(".json"))
    .map((name) => readJson(join(dir, name)));
}

function pssScores(record, pss) {
  const direct = pss.scoring.subscales.distress.items;
  const reverse = pss.scoring.subscales.coping.items;
  const answers = record.pss ?? {};
  const distress = direct.reduce((sum, id) => sum + (answers[id] ?? 0), 0);
  const coping = reverse.reduce((sum, id) => sum + (answers[id] ?? 0), 0);
  return { distress, coping, total: distress + (16 - coping) };
}

function buildRows(records, codebook, hypothesis) {
  const rows = [];
  for (const record of records) {
    const scores = pssScores(record, readJson(resolve("data/psych/pss10.json")));
    for (const situation of hypothesis.situations) {
      const chosen = record.choices?.[situation];
      const order = record.order?.[situation] ?? [];
      if (!chosen || order.length === 0) continue;
      const position = order.indexOf(chosen) + 1;
      if (position === 0) continue;
      rows.push({
        participant: record._file ?? "anonymous",
        situation,
        subscale: scores[hypothesis.subscale],
        position,
        chosen: order.some((optionId) => codebook.map[optionId] === hypothesis.code) &&
          codebook.map[chosen] === hypothesis.code ? 1 : 0,
        available: order.some((optionId) => codebook.map[optionId] === hypothesis.code) ? 1 : 0,
      });
    }
  }
  return rows.filter((row) => row.available === 1);
}

function sensitivity(rows, scores) {
  const bySituation = new Map();
  for (const row of rows) {
    if (!bySituation.has(row.situation)) bySituation.set(row.situation, []);
    bySituation.get(row.situation).push(row);
  }
  const leaveOneOut = [...bySituation.keys()].map((excluded) => {
    const subset = rows.filter((row) => row.situation !== excluded);
    if (subset.length < 10) return { excluded, beta: null };
    const z = standardize(subset.map((row) => row.subscale));
    subset.forEach((row, i) => { row.z = z[i]; });
    const fit = logisticFit(subset, "chosen", ["z", "position"]);
    return { excluded, beta: fit.coefficients[1], pValue: fit.pValue[1] };
  });

  const proportions = [...bySituation.entries()].map(([situation, group]) => ({
    situation,
    proportion: group.reduce((sum, row) => sum + row.chosen, 0) / group.length,
  }));
  const rho = spearman(
    proportions.map((entry) => entry.proportion),
    proportions.map((entry) => scores.get(entry.situation) ?? 0),
  );
  return { rho, leaveOneOut };
}

function main() {
  const folder = process.argv[2];
  if (!folder) {
    console.error("Usage: node tools/analysis/analyze.mjs <records-folder> [--out summary.json]");
    process.exit(2);
  }
  const outIndex = process.argv.indexOf("--out");
  const outPath = outIndex >= 0 ? process.argv[outIndex + 1] : null;

  const codebook = readJson(resolve("data/psych/codebook.json"));
  const pss = readJson(resolve("data/psych/pss10.json"));
  const records = readRecords(folder);
  if (records.length === 0) {
    console.error("No JSON records found in", folder);
    process.exit(1);
  }

  const matrices = records.map((record) => {
    const answers = record.pss ?? {};
    return pss.items.map((item) => answers[item.id] ?? 0);
  });

  const results = HYPOTHESES.map((hypothesis) => {
    const rows = buildRows(records, codebook, hypothesis);
    const z = standardize(rows.map((row) => row.subscale));
    rows.forEach((row, i) => { row.z = z[i]; });
    const fit = logisticFit(rows, "chosen", ["z", "position"]);
    const meanBySituation = new Map();
    for (const row of rows) {
      if (!meanBySituation.has(row.situation)) meanBySituation.set(row.situation, []);
      meanBySituation.get(row.situation).push(row.subscale);
    }
    const means = new Map([...meanBySituation].map(([key, values]) => [key, values.reduce((a, b) => a + b, 0) / values.length]));
    return {
      hypothesis: hypothesis.name,
      observations: rows.length,
      beta: fit.coefficients[1],
      oddsRatio: fit.oddsRatio[1],
      ci95: fit.ci95[1],
      pValue: fit.pValue[1],
      positionBeta: fit.coefficients[2],
      sensitivity: sensitivity(rows, means),
    };
  });

  const summary = {
    participants: records.length,
    alphaTotal: cronbachAlpha(matrices),
    alphaDistress: cronbachAlpha(matrices.map((row) => row.slice(0, 6))),
    alphaCoping: cronbachAlpha(matrices.map((row) => row.slice(6))),
    hypotheses: holm(results.map((result) => ({ name: result.hypothesis, pValue: result.pValue, result })))
      .map((entry) => ({ ...entry.result, adjustedPValue: entry.adjusted })),
    power240: HYPOTHESES.map((hypothesis) => ({
      hypothesis: hypothesis.name,
      effect: 0.2,
      power: powerSimulation(240, 0.2, 200),
    })),
    note: "Fixed-effects approximation: random intercepts by participant and situation are not implemented; mixed model requires a stats package.",
  };

  const text = JSON.stringify(summary, null, 2) + "\n";
  if (outPath) writeFileSync(outPath, text);
  else process.stdout.write(text);
}

main();
