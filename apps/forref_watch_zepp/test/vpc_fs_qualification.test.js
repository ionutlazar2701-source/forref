import assert from "node:assert/strict";
import * as fs from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { runVpcFsQualification } from "../utils/vpc_fs_qualification.js";

function sandbox(t) {
  const dir = fs.mkdtempSync(join(tmpdir(), "forref-vpc-fs-r2-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const retained = ["forref_pair_visual_v1.stage", "forref_pair_visual_v1.receipts", "forref_watch_goal_example.journal"];
  for (const name of retained) fs.writeFileSync(join(dir, name), "retain");
  const path = (value) => {
    assert.match(value, /^(data:\/\/)?forref_hw004_r2_scratch_[a-z0-9]+_\d+_[1-6]_(new|existing)\.tmp$/);
    return join(dir, value.replace(/^data:\/\//, ""));
  };
  const calls = [];
  const adapter = {
    ...fs.constants,
    openSync({ path: name, flag }) { calls.push(["open", name, flag]); return fs.openSync(path(name), flag); },
    writeSync({ fd, buffer, options }) {
      calls.push(["write", fd]);
      assert.equal(options.position, null);
      return fs.writeSync(fd, new Uint8Array(buffer));
    },
    closeSync({ fd }) { calls.push(["close", fd]); fs.closeSync(fd); return 0; },
    readFileSync({ path: name }) { return fs.readFileSync(path(name), "utf8"); },
    statSync({ path: name }) { return fs.statSync(path(name), { throwIfNoEntry: false }); },
    rmSync({ path: name }) { fs.rmSync(path(name)); return 0; },
    writeFileSync({ path: name, data }) { fs.writeFileSync(path(name), data); },
  };
  return { calls, adapter, verifyRetained: () => {
    assert.deepEqual(fs.readdirSync(dir).filter((name) => !name.startsWith("forref_hw004_r2_scratch_")).sort(), retained.sort());
    for (const name of retained) assert.equal(fs.readFileSync(join(dir, name), "utf8"), "retain");
  } };
}

test("six isolated combinations measure both missing and existing append files; read-back and cleanup are exact", (t) => {
  const { calls, adapter, verifyRetained } = sandbox(t);
  const logs = [];
  const report = runVpcFsQualification(adapter, (line) => logs.push(line));
  assert.deepEqual(report.map(({ flag }) => flag), [
    fs.constants.O_WRONLY | fs.constants.O_CREAT | fs.constants.O_APPEND,
    fs.constants.O_WRONLY | fs.constants.O_CREAT | fs.constants.O_APPEND,
    fs.constants.O_RDWR | fs.constants.O_CREAT | fs.constants.O_APPEND,
    fs.constants.O_RDWR | fs.constants.O_CREAT | fs.constants.O_APPEND,
    fs.constants.O_RDWR | fs.constants.O_CREAT,
    fs.constants.O_RDWR | fs.constants.O_CREAT,
  ]);
  assert.deepEqual(report.map(({ pathKind }) => pathKind), ["data://", "relative", "data://", "relative", "data://", "relative"]);
  const measured = report.flatMap(({ create, existing }) => existing ? [create, existing] : [create]);
  assert.equal(measured.length, 10);
  for (const result of measured) {
    assert.deepEqual(result, {
      stage: "pass", openType: "number", error: "-", descriptor: true, requested: 4, written: 4,
      close: 0, read: "string", prefix: true, exact: true, cleanup: "removed",
    });
  }
  assert.equal(calls.filter(([op]) => op === "open").length, 10);
  assert.equal(new Set(calls.filter(([op]) => op === "open").map(([, name]) => name)).size, 10);
  assert.equal(logs.length, 6);
  assert.doesNotMatch(logs.join("\n"), /scratch_|BASE|ADD/);
  verifyRetained();
});

test("invalid descriptors never reach write or close; creation and existing files report independently", (t) => {
  const { calls, adapter, verifyRetained } = sandbox(t);
  const logs = [];
  const report = runVpcFsQualification({
    ...adapter,
    openSync(request) {
      if (request.path.includes("_1_new")) return -42;
      if (request.path.includes("_1_existing")) return { sensitive: "not-an-fd" };
      return adapter.openSync(request);
    },
  }, (line) => logs.push(line));
  assert.deepEqual(
    [report[0].create, report[0].existing].map(({ stage, openType, error, written }) => [stage, openType, error, written]),
    [["descriptor-invalid", "number", -42, "-"], ["descriptor-invalid", "object", "-", "-"]],
  );
  assert.equal(calls.filter(([op]) => op === "write").length, 8);
  assert.equal(calls.filter(([op]) => op === "close").length, 8);
  assert.doesNotMatch(logs.join("\n"), /not-an-fd/);
  verifyRetained();
});

test("short writes, lost prefix and uncertain close are not qualified; no fallback write occurs", (t) => {
  const { calls, adapter } = sandbox(t);
  const report = runVpcFsQualification({
    ...adapter,
    writeSync(args) {
      if (calls.at(-1)[1].includes("_1_new")) return 0;
      return adapter.writeSync(args);
    },
    // Drop the append mode only for the existing first fixture, to exercise verification.
    openSync(args) {
      return adapter.openSync(args.path.includes("_1_existing") ? { ...args, flag: args.flag & ~fs.constants.O_APPEND } : args);
    },
    closeSync(args) {
      const code = adapter.closeSync(args);
      return calls.findLast(([op]) => op === "open")[1].includes("_2_new") ? -9 : code;
    },
  }, () => {});
  assert.equal(report[0].create.stage, "write-count");
  assert.equal(report[0].existing.stage, "read-back");
  assert.equal(report[0].existing.prefix, false);
  assert.equal(report[0].existing.exact, false);
  assert.equal(report[1].create.stage, "close");
  assert.equal(report[1].create.cleanup, "close-uncertain");
  assert.equal(calls.filter(([op]) => op === "open").length, 10);
  assert.equal(calls.filter(([op]) => op === "write").length, 9);
});

test("unknown presence and invalid bindings fail closed without opening or deleting any file", () => {
  const adapter = {
    O_WRONLY: 1, O_CREAT: 4, O_APPEND: 8,
    statSync: () => { throw new Error("storage"); },
    openSync: () => assert.fail("not absent"),
    rmSync: () => assert.fail("not a disposable file"),
  };
  const report = runVpcFsQualification(adapter, () => {});
  assert.equal(report[0].create.stage, "scratch-not-absent");
  assert.equal(report[0].existing.stage, "scratch-not-absent");
  assert.equal(report[2].flag, null);
  assert.deepEqual(report[2].bits, ["undefined", 4, 8]);
});
