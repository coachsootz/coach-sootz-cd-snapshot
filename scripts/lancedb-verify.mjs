#!/usr/bin/env node
import { homedir } from "os";
import { join } from "path";
import { createRequire } from "module";

const S = join(homedir(), ".openclaw");
const req = createRequire(join(S, "plugin-runtimes/memory-lancedb/lancedb/package.json"));
const { connect } = req("@lancedb/lancedb");
const q = process.argv.slice(2).join(" ") || "how to structure a content funnel";

async function embed(t) {
  const r = await fetch("http://localhost:11434/api/embeddings", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ model: "nomic-embed-text", prompt: t })
  });
  return (await r.json()).embedding;
}

const db = await connect(join(S, "memory/lancedb"));
const table = await db.openTable("memories");
console.log("Total rows:", await table.countRows());
const res = await table.search(await embed(q)).limit(3).toArray();
console.log("Query:", q);
for (const r of res) {
  console.log(`-- cat=${r.category} dim=${r.vector.length} dist=${r._distance?.toFixed(4)}`);
  console.log(String(r.text).slice(0, 140));
}
