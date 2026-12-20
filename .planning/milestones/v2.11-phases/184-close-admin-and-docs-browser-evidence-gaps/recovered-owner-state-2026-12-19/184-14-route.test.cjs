"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { spawnSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const { gzipSync } = require("node:zlib");
const { parseToolchainIdentity, parseMixLock, transformLock, verifyFiveLockSet, readPinnedLockInputs, writeFiveLocks, lockRegistryRows,
  hexRequirementEquivalent, verifySwooshRequirement, validateReleaseMetadata, validateArchiveDigestProof, releaseFixtureProofs,
  validateRegistryReceipt, validateCacheCopyProof, readTarMembers, inspectOfficialArchive, verifyCommand, gateStage,
  verifyPriorDockerReceipts, inspectRetainedPriorRoot, validateNoOpenConsumer, selftest, main, ownerPorcelainDigestFromOutput, sha256 } = require("./184-14-route.cjs");
const routeFile = path.join(__dirname, "184-14-route.cjs");

function validTap() {
  const count = fs.readFileSync(__filename, "utf8").match(/\btest\s*\(/g).length;
  const cases = Array.from({ length: count }, (_, index) => `ok ${index + 1} - fixture ${index + 1}`).join("\n");
  return `TAP version 13\n${cases}\n1..${count}\n# tests ${count}\n# pass ${count}\n# fail 0\n# cancelled 0\n# skipped 0\n# todo 0\n`;
}

function commandReceipt(name, stdout, extras = {}) {
  const routeBytes = fs.readFileSync(routeFile);
  const testBytes = fs.readFileSync(__filename);
  return {
    schema: "phase184-14-command-transcript.v1",
    planSha256: "b255d2ead4df51371d79808766c04a954bd3eb37c7d99bef33fca1288212f6ce",
    sourceBefore: sha256(routeBytes), sourceAfter: sha256(routeBytes), testSourceSha256: sha256(testBytes),
    command: ["node", "--test", ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-route.test.cjs"],
    cwd: path.resolve(__dirname, "../../.."), toolIdentity: "functions.exec_command", startedAt: new Date().toISOString(),
    initial: { stdoutChunk: stdout, stderrChunk: "", exitCode: 0, returnedSessionId: null, timedOut: false },
    polls: [], rawOutputSha256: sha256(stdout), rawErrorSha256: sha256(""), ...extras,
  };
}

function makeTar(entries) {
  const blocks = [];
  const field = (header, offset, length, value) => Buffer.from(value).copy(header, offset, 0, Math.min(length, Buffer.byteLength(value)));
  const octal = (header, offset, length, value) => field(header, offset, length, `${value.toString(8).padStart(length - 1, "0")}\0`);
  for (const entry of entries) {
    const data = Buffer.from(entry.data ?? "");
    const header = Buffer.alloc(512);
    field(header, 0, 100, entry.name);
    octal(header, 100, 8, entry.mode ?? 0o644);
    octal(header, 108, 8, 0); octal(header, 116, 8, 0);
    octal(header, 124, 12, data.length); octal(header, 136, 12, 0);
    header.fill(0x20, 148, 156);
    header[156] = entry.type === "directory" ? 0x35 : 0x30;
    field(header, 257, 6, "ustar\0"); field(header, 263, 2, "00");
    let sum = 0; for (const byte of header) sum += byte;
    field(header, 148, 8, `${sum.toString(8).padStart(6, "0")}\0 `);
    blocks.push(header, data);
    if (data.length % 512) blocks.push(Buffer.alloc(512 - data.length % 512));
  }
  blocks.push(Buffer.alloc(1024));
  return Buffer.concat(blocks);
}

test("toolchain accepts OTP patch only from the Hex runtime field", () => {
  const output = {
    elixir: "Erlang/OTP 27 [erts-15.2.7.9] [source] [64-bit] [smp:2:2] [ds:2:2:10] [async-threads:1] [jit]\n\nElixir 1.18.4 (compiled with Erlang/OTP 27)\n",
    mix: "Erlang/OTP 27 [erts-15.2.7.9] [source] [64-bit] [smp:2:2] [ds:2:2:10] [async-threads:1] [jit]\n\nMix 1.18.4 (compiled with Erlang/OTP 27)\n",
    hex: "Hex:    2.6.0\nElixir: 1.18.4\nOTP:    27.3.4.13\n\nBuilt with: Elixir 1.18.0 and OTP 27.3.4.9\n",
  };

  assert.deepEqual(parseToolchainIdentity(output), {
    elixirVersion: "1.18.4",
    otpMajor: "27",
    mixVersion: "1.18.4",
    hexVersion: "2.6.0",
    hexOtp: "27.3.4.13",
  });
});

test("toolchain rejects the OTP patch when it appears only in Hex build metadata", () => {
  const output = {
    elixir: "Erlang/OTP 27 [erts-15.2.7.9]\n\nElixir 1.18.4 (compiled with Erlang/OTP 27)\n",
    mix: "Erlang/OTP 27 [erts-15.2.7.9]\n\nMix 1.18.4 (compiled with Erlang/OTP 27)\n",
    hex: "Hex: 2.6.0\nElixir: 1.18.4\nOTP: 27.3.4.9\n\nBuilt with: Elixir 1.18.0 and OTP 27.3.4.13\n",
  };

  assert.throws(() => parseToolchainIdentity(output), /runtime identity differs/);
});

test("toolchain rejects duplicate runtime identity fields", () => {
  const output = {
    elixir: "Erlang/OTP 27 [erts-15.2.7.9]\n\nElixir 1.18.4 (compiled with Erlang/OTP 27)\n",
    mix: "Erlang/OTP 27 [erts-15.2.7.9]\n\nMix 1.18.4 (compiled with Erlang/OTP 27)\n",
    hex: "Hex: 2.6.0\nElixir: 1.18.4\nOTP: 27.3.4.13\nOTP: 27.3.4.13\n",
  };

  assert.throws(() => parseToolchainIdentity(output), /must appear exactly once/);
});

test("toolchain rejects a conflicting Mix runtime OTP major", () => {
  const output = {
    elixir: "Erlang/OTP 27 [erts-15.2.7.9]\n\nElixir 1.18.4 (compiled with Erlang/OTP 27)\n",
    mix: "Erlang/OTP 26 [erts-14.2.5]\n\nMix 1.18.4 (compiled with Erlang/OTP 26)\n",
    hex: "Hex: 2.6.0\nElixir: 1.18.4\nOTP: 27.3.4.13\n",
  };

  assert.throws(() => parseToolchainIdentity(output), /inconsistent/);
});

test("production selftest replays accepted and blocked receipts without effects", () => {
  const result = selftest();
  assert.equal(result.status, "passed");
  assert.equal(result.blockedBeforeInitialization, true);
  assert.equal(result.acceptedReceiptReplay, true);
  assert.deepEqual(result.liveHandlers, ["prepare-locks", "prefetch", "start-local", "run-hosted", "run-preview", "finalize"]);
});

test("owner porcelain digest preserves leading status spaces from raw git output", () => {
  const output = " M owner-file\0?? new-owner-file\0";
  const expected = sha256([" M owner-file", "?? new-owner-file"].sort().join("\0"));
  assert.equal(ownerPorcelainDigestFromOutput(output), expected);
});

test("production stage gate blocks preallocation before candidate-free evidence", () => {
  assert.throws(() => gateStage({ stages: {} }, "preallocation"), /candidate-free/);
});

test("production finalize selector records a pre-init stop with zero effects through injected IO", () => {
  const writes = new Map();
  const snapshot = { head: "fixture-head", paths: {} };
  const reports = { "fixture-report": "fixture-sha" };
  const terminal = main(["finalize"], {
    evidence: {
      schema: "phase184-14-route-evidence.v1", routeId: "fixture", planSha256: "fixture-plan",
      sourceSealSha256: null, effectCounters: Object.fromEntries(["lockPreparation", "cacheStage", "offlinePrefetch",
        "candidateAllocation", "push", "dispatch", "preview"].map((key) => [key, 0])),
      commands: {}, stages: {}, firstStop: null, terminal: null,
    },
    evidenceFile: "fixture/evidence.json",
    retainedDir: "fixture/retained",
    ownerSnapshot: () => snapshot,
    protectedReportPreimages: () => reports,
    checkReadiness: () => ({ problems: ["fixture recipe gap"] }),
    writeJson: (file, value) => writes.set(file, structuredClone(value)),
  });
  assert.equal(terminal.disposition, "blocked");
  assert.equal(terminal.preInitialization, true);
  assert.equal(terminal.ownerSnapshotMatches, true);
  assert.equal(terminal.ownerIndexMatches, true);
  assert.equal(terminal.ownerPorcelainMatches, true);
  assert.match(terminal.firstStop.reason, /fixture recipe gap/);
  assert.ok(Object.values(terminal.effectCounters).every((count) => count === 0));
  assert.equal(writes.get("fixture/evidence.json").terminal.disposition, "blocked");
});

test("live CLI selectors are reachable and fail closed before route initialization", () => {
  const root = "/private/tmp/mailglass-v211-phase184-14";
  assert.equal(fs.existsSync(root), false, "test requires the live route root to remain uninitialized");
  const selectors = ["prepare-locks", "prefetch", "start-local", "run-hosted", "run-preview"];
  for (const selector of selectors) {
    const result = spawnSync(process.execPath, [routeFile, selector], { encoding: "utf8", timeout: 10_000 });
    assert.notEqual(result.status, 0, `${selector} must not proceed without route receipts`);
    assert.match(result.stderr, /route (evidence|source seal) has not been initialized/);
  }
  assert.equal(fs.existsSync(root), false, "blocked live selectors must not allocate route roots");
});

test("readiness exposes incomplete live recipes instead of admitting effects", () => {
  const result = spawnSync(process.execPath, [routeFile, "check-readiness"], { encoding: "utf8", timeout: 20_000 });
  assert.notEqual(result.status, 0);
  const readiness = JSON.parse(result.stdout);
  assert.equal(readiness.ready, false);
  assert.ok(readiness.problems.some((problem) => problem.includes("recipe incomplete")));
});

test("tracked command accepts complete TAP and rejects truncated, skipped, or mismatched output", () => {
  const stdout = validTap();
  assert.doesNotThrow(() => verifyCommand("tests", commandReceipt("tests", stdout)));
  assert.throws(() => verifyCommand("tests", commandReceipt("tests", stdout.replace(/# todo \d+\n$/, ""))), /incomplete|digest/);
  assert.throws(() => verifyCommand("tests", commandReceipt("tests", stdout.replace("# skipped 0", "# skipped 1"))), /incomplete|skipped/);
  assert.throws(() => verifyCommand("tests", { ...commandReceipt("tests", stdout), command: ["node", "--test"] }), /argv/);
  assert.throws(() => verifyCommand("tests", { ...commandReceipt("tests", stdout), initial: { ...commandReceipt("tests", stdout).initial, exitCode: 1 } }), /exit/);
});

test("tracked command joins partial output only from the same terminal session", () => {
  const stdout = validTap();
  const split = Math.floor(stdout.length / 2);
  const first = stdout.slice(0, split);
  const second = stdout.slice(split);
  const receipt = commandReceipt("tests", "");
  receipt.initial = { stdoutChunk: first, stderrChunk: "", exitCode: null, returnedSessionId: "exec-session-7", timedOut: false };
  receipt.polls = [{ sequence: 1, calledSessionId: "exec-session-7", stdoutChunk: second, stderrChunk: "",
    exitCode: 0, returnedSessionId: "exec-session-7", timedOut: false }];
  receipt.rawOutputSha256 = sha256(stdout);
  assert.doesNotThrow(() => verifyCommand("tests", receipt));
  receipt.polls[0].calledSessionId = "different-session";
  assert.throws(() => verifyCommand("tests", receipt), /poll is invalid/);
});

test("D-34 transforms exactly the five pinned lock graphs", () => {
  const inputs = readPinnedLockInputs();
  assert.equal(inputs.length, 5);
  for (const input of inputs) {
    assert.equal(sha256(input.bytes), input.originalHash);
    assert.equal(sha256(input.output), input.finalHash);
    const before = parseMixLock(input.bytes.toString("utf8"));
    const after = parseMixLock(input.output.toString("utf8"));
    assert.deepEqual(after.map((row) => row.name), before.map((row) => row.name));
    for (let index = 0; index < before.length; index++) {
      if (before[index].name !== "swoosh" && before[index].name !== "idna") assert.equal(after[index].line, before[index].line);
    }
  }
});

test("D-34 lock preparation rejects changed input bytes, missing workspaces, and malformed constraints", () => {
  const inputs = readPinnedLockInputs();
  assert.throws(() => verifyFiveLockSet(inputs.slice(0, 4)), /five unique/);
  const drifted = inputs.map((row) => ({ ...row }));
  drifted[0].bytes = Buffer.concat([drifted[0].bytes, Buffer.from("# unapproved\n")]);
  assert.throws(() => verifyFiveLockSet(drifted), /original input mismatch/);
  const source = inputs[0].bytes.toString("utf8").replace('>= 6.0.0 and < 8.0.0', '>= 6.0.0 and < 7.0.0');
  assert.throws(() => transformLock(source), /bound is missing or ambiguous/);
  const rawLock = inputs[0].bytes.toString("utf8");
  const duplicate = `${rawLock.slice(0, -2)}  "swoosh": {:hex, :swoosh, "1.0.0", "${"a".repeat(64)}", [:mix], [], "hexpm", "${"b".repeat(64)}"},\n}\n`;
  assert.throws(() => parseMixLock(duplicate), /package list is empty or duplicated/);
});

test("D-35 release proof requires exact official metadata, requirements, URLs, and both checksums", () => {
  const proofs = releaseFixtureProofs();
  for (const proof of proofs) {
    assert.equal(validateReleaseMetadata({ name: proof.name, metadata: proof.metadata, metadataUrl: proof.metadataUrl,
      effectiveUrl: proof.metadataEffectiveUrl, status: proof.status }).status, 200);
    assert.equal(validateArchiveDigestProof({ name: proof.name, archiveUrl: proof.archiveUrl,
      effectiveUrl: proof.archiveEffectiveUrl, status: proof.status,
      outerSha256: proof.outerSha256, innerSha256: proof.innerSha256 }).outerSha256, proof.outerSha256);
  }
  const [swoosh] = proofs;
  assert.throws(() => validateReleaseMetadata({ name: swoosh.name, metadata: swoosh.metadata, metadataUrl: "https://example.invalid/release",
    effectiveUrl: swoosh.metadataEffectiveUrl }), /origin or HTTP status/);
  assert.throws(() => validateReleaseMetadata({ name: swoosh.name, metadata: swoosh.metadata, metadataUrl: swoosh.metadataUrl,
    effectiveUrl: swoosh.metadataEffectiveUrl, status: 302 }), /origin or HTTP status/);
  assert.throws(() => validateReleaseMetadata({ name: swoosh.name, metadataUrl: swoosh.metadataUrl, effectiveUrl: swoosh.metadataEffectiveUrl,
    metadata: JSON.stringify({ name: "swoosh", version: "1.31.0" }) }), /release identity/);
  assert.throws(() => validateReleaseMetadata({ name: swoosh.name, metadataUrl: swoosh.metadataUrl, effectiveUrl: swoosh.metadataEffectiveUrl,
    metadata: JSON.stringify({ name: "swoosh", version: "1.30.0",
    requirements: { idna: { requirement: ">= 6.0.0 and < 9.0.0", optional: true } } }) }), /exact required idna edge/);
  assert.throws(() => validateArchiveDigestProof({ name: swoosh.name, archiveUrl: swoosh.archiveUrl,
    effectiveUrl: "https://mirror.invalid/archive", outerSha256: swoosh.outerSha256, innerSha256: swoosh.innerSha256 }), /origin or HTTP status/);
  assert.throws(() => validateArchiveDigestProof({ name: swoosh.name, archiveUrl: swoosh.archiveUrl,
    effectiveUrl: swoosh.archiveEffectiveUrl, outerSha256: swoosh.outerSha256, innerSha256: "0".repeat(64) }), /checksums differ/);
  assert.throws(() => inspectOfficialArchive("swoosh", Buffer.from("not a tar")), /outer checksum/);
});

test("Hex archive parser validates safe members, padding, and checksum fields", () => {
  const archive = makeTar([{ name: "CHECKSUM", data: "a".repeat(64) }, { name: "payload/file.txt", data: "hello" },
    { name: "payload/", type: "directory" }]);
  const members = readTarMembers(archive);
  assert.equal(members.get("CHECKSUM").data.toString(), "a".repeat(64));
  assert.equal(members.get("payload/file.txt").data.toString(), "hello");
  assert.equal(members.get("payload").type, "directory");
  assert.throws(() => readTarMembers(makeTar([{ name: "../escape", data: "no" }])), /unsafe member path/);
  const corrupted = Buffer.from(archive); corrupted[0] ^= 1;
  assert.throws(() => readTarMembers(corrupted), /header checksum mismatch/);
});

test("D-34 uses installed Hex to compare the exact five Swoosh idna edges", () => {
  const inputs = readPinnedLockInputs();
  const materials = releaseFixtureProofs().map((proof) => ({ name: proof.name,
    metadata: validateReleaseMetadata({ name: proof.name, metadata: proof.metadata, metadataUrl: proof.metadataUrl,
      effectiveUrl: proof.metadataEffectiveUrl, status: proof.status }) }));
  assert.equal(hexRequirementEquivalent(">= 6.0.0 and < 9.0.0", ">= 6.0.0 and < 9.0.0"), true);
  assert.equal(hexRequirementEquivalent(">= 6.0.0 and < 8.0.0", ">= 6.0.0 and < 9.0.0"), false);
  assert.equal(verifySwooshRequirement(inputs, materials).workspaces, 5);
});

test("offline cache proof binds schema, repo, exact records, copy bytes, and independent inode", () => {
  const root = fs.mkdtempSync(path.join(fs.realpathSync(require("node:os").tmpdir()), "mailglass-phase184-14-lock-fixture-"));
  try {
    writeFiveLocks(readPinnedLockInputs(), root, { fixtureRoot: true });
    const graph = lockRegistryRows(root);
    assert.equal(graph.workspaceEntries, 282);
    assert.equal(graph.rows.length, 124);
    const receipt = { schema: 5, repoUrl: "https://repo.hex.pm", recordsChecked: graph.rows.length, records: graph.rows };
    assert.equal(validateRegistryReceipt(receipt, graph.rows), true);
    assert.throws(() => validateRegistryReceipt({ ...receipt, records: graph.rows.slice(1) }, graph.rows), /registry schema, repo, count, or exact/);
    const cache = { schema: 5, sourceBytes: 8047831, sourceSha256: "10be1860e7b3c66e541db8a42397336437da75a7bee5576643f8ad9563e9d0b5",
      sourceRepo: "hexpm", sourceUrl: "https://repo.hex.pm", effectiveRepo: "hexpm", effectiveUrl: "https://repo.hex.pm",
      records: 124, uniqueRecords: 124, workspaceEntries: 282, copyBytes: 8047831,
      copySha256: "10be1860e7b3c66e541db8a42397336437da75a7bee5576643f8ad9563e9d0b5", offline: true,
      cachePathIsCopy: true, singleLink: true, independentInode: true };
    assert.equal(validateCacheCopyProof(cache), true);
    assert.throws(() => validateCacheCopyProof({ ...cache, independentInode: false }), /owner cache, registry schema/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test("prior Docker replay verifies full baseline alias rows and preserves missing current rows as a stop", () => {
  const root = fs.mkdtempSync(path.join(fs.realpathSync(require("node:os").tmpdir()), "mailglass-phase184-14-docker-fixture-"));
  try {
    const id = `sha256:${"f".repeat(64)}`;
    const before = { ID: id, Repository: "hexpm/elixir", Tag: "1.19.5-erlang-28.4.3", Digest: `sha256:${"9".repeat(64)}` };
    const after = { ID: id, Repository: "hexpm/elixir-amd64", Tag: "1.19.5-erlang-28.4.3", Digest: `sha256:${"1".repeat(64)}` };
    const fillers = Array.from({ length: 235 }, (_, index) => ({
      ID: `sha256:${String(index).padStart(64, "0")}`, Repository: `fixture/${index}`, Tag: "latest", Digest: "<none>",
    }));
    const rows = [after, ...fillers.reverse(), before];
    const imageBytes = Buffer.from(rows.map((row) => JSON.stringify(row)).join("\n") + "\n");
    const command = { exitCode: 0, stdoutBytes: imageBytes.length, stdoutSha256: sha256(imageBytes),
      stdoutGzipBase64: gzipSync(imageBytes).toString("base64") };
    const containerHash = "a".repeat(64), networkHash = "b".repeat(64), volumeHash = "c".repeat(64);
    const baseline = { schema: "phase184-13-docker-baseline.v1", commands: {
      images: command, containers: { stdoutSha256: containerHash }, networks: { stdoutSha256: networkHash }, volumes: { stdoutSha256: volumeHash },
    } };
    const baselineFile = path.join(root, "docker-pre-mutation-baseline.json");
    fs.writeFileSync(baselineFile, JSON.stringify(baseline));
    const closeout = { schema: "phase184-13-docker-closeout.v1", baselinePath: path.relative(path.resolve(__dirname, "../../.."), baselineFile),
      images: { baselineSha256: command.stdoutSha256, currentSha256: "d".repeat(64), baselineCount: 237, currentCount: 237,
        addedIds: [], removedIds: [], stableChanged: [{ id, before: { Repository: before.Repository, Digest: before.Digest },
          after: { Repository: after.Repository, Digest: after.Digest } }] },
      containers: { baselineSha256: containerHash }, networks: { baselineSha256: networkHash }, volumes: { baselineSha256: volumeHash },
      disk: { baselineSha256: "e".repeat(64), currentSha256: "e".repeat(64), baselineBytes: 10, currentBytes: 10,
        changedBefore: ["unattributed"], changedAfter: ["changed"] } };
    const closeoutFile = path.join(root, "docker-closeout.json");
    fs.writeFileSync(closeoutFile, JSON.stringify(closeout));
    const custody = { docker: { recordPath: path.relative(path.resolve(__dirname, "../../.."), closeoutFile),
      recordSha256: sha256(fs.readFileSync(closeoutFile)), taskResourcesCreated: [], taskResourcesRemoved: [] } };
    const result = verifyPriorDockerReceipts(root, custody, () => ({ images: Array.from({ length: 287 }, (_, index) => `row-${index}`),
      containers: [], networks: [], volumes: [] }));
    assert.equal(result.baselineImageRows, 237);
    assert.deepEqual(result.aliases, [{ id, beforePresent: true, afterPresent: true, sameBaselineTag: true,
      baselineTags: [before.Tag, after.Tag] }]);
    assert.equal(result.currentRowsPresent, false);
    assert.equal(result.currentInventory.images.length, 287);
    assert.equal(result.diskObservation.attribution, "unattributed");
    const tampered = structuredClone(closeout);
    tampered.images.stableChanged[0].after.Digest = `sha256:${"2".repeat(64)}`;
    fs.writeFileSync(closeoutFile, JSON.stringify(tampered));
    assert.throws(() => verifyPriorDockerReceipts(root, { docker: { ...custody.docker,
      recordSha256: sha256(fs.readFileSync(closeoutFile)) } }, () => ({ images: [], containers: [], networks: [], volumes: [] })),
    /alias claim does not match/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});

test("prior-root retention requires exact marker, device/inode identity, empty contents, and no users", () => {
  const root = fs.mkdtempSync(path.join(fs.realpathSync(require("node:os").tmpdir()), "mailglass-phase184-14-root-fixture-"));
  try {
    const stat = fs.lstatSync(root);
    const nonce = "fixture-nonce";
    fs.writeFileSync(path.join(root, ".route-owner.json"), JSON.stringify({ schema: "phase184-13-owned-root.v1", root, nonce,
      dev: stat.dev, ino: stat.ino }));
    for (const name of ["attempts", "outputs", "source"]) fs.mkdirSync(path.join(root, name));
    const row = { path: root, nonceMatch: true, deviceMatch: true, inodeMatch: true };
    assert.equal(validateNoOpenConsumer({ status: 1, stdout: "", stderr: "" }, root), true);
    assert.throws(() => validateNoOpenConsumer({ status: 1, stdout: "", stderr: "lsof: warning: incomplete device cache" }, root), /unknown consumer/);
    assert.throws(() => validateNoOpenConsumer({ status: 1, stdout: "", stderr: "" , error: new Error("spawn failed") }, root), /unknown consumer/);
    const retained = inspectRetainedPriorRoot(row, [".route-owner.json", "attempts", "outputs", "source"]);
    assert.equal(retained.retained, true);
    assert.equal(retained.dev, stat.dev);
    assert.throws(() => inspectRetainedPriorRoot({ ...row, inodeMatch: false }, [".route-owner.json", "attempts", "outputs", "source"]), /identity or contents/);
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
});
