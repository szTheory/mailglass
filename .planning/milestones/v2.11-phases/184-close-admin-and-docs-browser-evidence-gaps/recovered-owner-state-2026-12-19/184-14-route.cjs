"use strict";

const { createHash, randomUUID } = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { gunzipSync } = require("node:zlib");

const OWNER_ROOT = path.resolve(__dirname, "../../..");
const PHASE_DIR = __dirname;
const PLAN_FILE = path.join(PHASE_DIR, "184-14-PLAN.md");
const TEST_FILE = path.join(PHASE_DIR, "184-14-route.test.cjs");
const REVIEW_FILE = path.join(PHASE_DIR, "184-14-review-gate.exs");
const VERIFY_FILE = path.join(PHASE_DIR, "184-14-verify-reconciliation.cjs");
const PATCH_RELATIVE = ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-07-CANDIDATE.patch";
const PATCH_FILE = path.join(OWNER_ROOT, PATCH_RELATIVE);
const PLAN_SHA256 = "b255d2ead4df51371d79808766c04a954bd3eb37c7d99bef33fca1288212f6ce";
const PATCH_SHA256 = "b2c7c557cd21d1c5a82633a94e081005f68bd70412f4f3e3e145d02525206907";
const BASE_COMMIT = "a295e9a950e14d7ce3ec9456f31fbda864933580";
const BASE_TREE = "55274beccd045fff361aead1732b14e5e00d587f";
const ROUTE_ROOT = "/private/tmp/mailglass-v211-phase184-14";
const PREFLIGHT_ROOT = `${ROUTE_ROOT}-preflight`;
const SCRATCH_ROOT = `${ROUTE_ROOT}-scratch`;
const EVIDENCE_FILE = path.join(PHASE_DIR, "184-14-route-EVIDENCE.json");
const RETAINED_DIR = path.join(PHASE_DIR, "184-14-retained");
const SEAL_FILE = path.join(RETAINED_DIR, "source-seal.json");
const PRIOR_CUSTODY_FILE = path.join(RETAINED_DIR, "prior-custody.json");
const TERMINAL_FILE = path.join(RETAINED_DIR, "terminal-readback-route.json");
const PLAYWRIGHT_IMAGE = "mcr.microsoft.com/playwright:v1.65.1-noble";
const TOOLCHAIN = {
  elixir: path.join(os.homedir(), ".asdf/installs/elixir/1.18.4-otp-27/bin/elixir"),
  mix: path.join(os.homedir(), ".asdf/installs/elixir/1.18.4-otp-27/bin/mix"),
  otpBin: path.join(os.homedir(), ".asdf/installs/erlang/27.3.4.13/bin"),
};
const HEX_EBIN = path.join(os.homedir(), ".mix/archives/hex-2.6.0/hex-2.6.0/ebin");
const EFFECT_COUNTERS = Object.freeze([
  "lockPreparation", "cacheStage", "offlinePrefetch", "candidateAllocation", "push", "dispatch", "preview",
]);
const COMMANDS = Object.freeze({
  syntax: ["node", "--check", ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-route.cjs"],
  tests: ["node", "--test", ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-route.test.cjs"],
  selftest: ["node", ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-route.cjs", "selftest"],
});
const LIVE_SELECTORS = Object.freeze([
  "prepare-locks", "prefetch", "start-local", "run-hosted", "run-preview", "finalize",
]);
const LIVE_EFFECT_RECIPES = Object.freeze({
  "prepare-locks": { status: "implemented", boundary: "five isolated mode-0400 lock outputs; no owner lock writes" },
  prefetch: { status: "implemented", boundary: "one offline Hex prefetch against an independent mode-0400 cache copy" },
  "start-local": { status: "not-implemented", boundary: "one isolated candidate and local check sequence" },
  "run-hosted": { status: "not-implemented", boundary: "one scoped push and one exact workflow dispatch" },
  "run-preview": { status: "not-implemented", boundary: "one loopback-only isolated preview after hosted gates" },
  finalize: { status: "implemented", boundary: "read-only terminal replay and owner/report preimage check" },
});
const LOCK_PINS = Object.freeze([
  { file: "mix.lock", originalOid: "958f0a51f65a068133f4b0397bafba72172d6034", originalHash: "be42511b91a79952d60f3c5460d81d676108c9843a340d35da25361975640cea", finalHash: "83e7b6dba8c56eeb6752b6abecfae3c9ef94091803ea55339665b8b2ad744d78" },
  { file: "mailglass_admin/mix.lock", originalOid: "052fa7cb413b94de9a2eacdd95026a06c9f272e6", originalHash: "b8ace92a063ff69cdbfee937059ea2322cede04134814c2a3de531d517a04702", finalHash: "379191e96681218695d25474a5acbc7e5159341b189eeda3b4878c58cab63600" },
  { file: "mailglass_inbound/mix.lock", originalOid: "294ffdf18d6d68e3c3b929466a152b853d4e1445", originalHash: "a07dbc4b35f271245b4aaa0dfdfe4b3785b7a91e8a6497f6f5a889588fb679b5", finalHash: "d30d09df50f1d7b9d2f05321ed05a0665cb686ae9ea836d01c66af105d758310" },
  { file: "reference/demo_app/mix.lock", originalOid: "19f6351d0fa0a1cc13e6336c6b5c5f8e17e007f2", originalHash: "fb4cbca9164e5def4b281adf6a4702bf483351815ea5efbf39a49fda986e31d2", finalHash: "36349375b12e61d143f6416ec698c1786066545c051fa1936035a945bda62258" },
  { file: "reference/host_app/mix.lock", originalOid: "dac9379ed406b7900d38feb6bca0c0cb24ac7d73", originalHash: "606e3e92ef03e4f5fb1031cc1a2f08ee3e3aa871551135e4a37abf77af371e91", finalHash: "ddf337c89669c9742738185cbda9c3feefd52774d134f7019434a66ee95968ba" },
]);
const RELEASE_PINS = Object.freeze({
  swoosh: { version: "1.30.0", inner: "a0904169dce7777d4decb80fb01b51eb317e6d140e9f6f00a8e2562426ae06e8", outer: "d1b553f5264ae39fb299e0da12e01e33aaba49c2509757065ca3aef06e659b0c" },
  idna: { version: "8.0.0", inner: "bb8795a18aadce07dce6a3928c4fcae74ac66eaf95186b46ea11598bccc719f9", outer: "e0c5ce7846f14515af66142a55b8097d5f46d10df9235e781f168bef5622bcf9" },
});
const RELEASE_URLS = Object.freeze({
  "swoosh:metadata": "https://hex.pm/api/packages/swoosh/releases/1.30.0",
  "swoosh:archive": "https://repo.hex.pm/tarballs/swoosh-1.30.0.tar",
  "idna:metadata": "https://hex.pm/api/packages/idna/releases/8.0.0",
  "idna:archive": "https://repo.hex.pm/tarballs/idna-8.0.0.tar",
});
const LOCK_WORKSPACES = Object.freeze(["core", "admin", "inbound", "demo", "host"]);
const CACHE_SOURCE = path.join(os.homedir(), ".hex/cache.bin");
const CACHE_BYTES = 8_047_831;
const CACHE_SHA256 = "10be1860e7b3c66e541db8a42397336437da75a7bee5576643f8ad9563e9d0b5";
const HEX_REPO_URL = "https://repo.hex.pm";

function requireOne(text, pattern, label) {
  const rows = [...text.matchAll(pattern)];
  if (rows.length !== 1) throw new Error(`${label} must appear exactly once`);
  return rows[0];
}

function parseToolchainIdentity(output) {
  if (!output || typeof output !== "object") throw new Error("toolchain output is missing");
  const { elixir, mix, hex } = output;
  if (![elixir, mix, hex].every((value) => typeof value === "string" && value.length > 0)) {
    throw new Error("toolchain command output is missing");
  }

  const elixirRuntimeMajor = requireOne(elixir, /^Erlang\/OTP ([0-9]+) \[/gm, "Elixir runtime OTP major")[1];
  const elixirVersion = requireOne(elixir, /^Elixir ([0-9]+\.[0-9]+\.[0-9]+) \(compiled with Erlang\/OTP ([0-9]+)\)$/gm,
    "Elixir version");
  if (elixirVersion[2] !== elixirRuntimeMajor) throw new Error("Elixir runtime OTP major is inconsistent");

  const mixRuntimeMajor = requireOne(mix, /^Erlang\/OTP ([0-9]+) \[/gm, "Mix runtime OTP major")[1];
  const mixVersion = requireOne(mix, /^Mix ([0-9]+\.[0-9]+\.[0-9]+) \(compiled with Erlang\/OTP ([0-9]+)\)$/gm,
    "Mix version");
  if (mixVersion[2] !== mixRuntimeMajor || mixRuntimeMajor !== elixirRuntimeMajor) {
    throw new Error("Mix runtime OTP major is inconsistent");
  }

  const hexVersion = requireOne(hex, /^Hex:\s*([^\s]+)\s*$/gm, "Hex version")[1];
  const hexElixirVersion = requireOne(hex, /^Elixir:\s*([^\s]+)\s*$/gm, "Hex runtime Elixir version")[1];
  const hexOtp = requireOne(hex, /^OTP:\s*([^\s]+)\s*$/gm, "Hex runtime OTP patch")[1];
  if (elixirVersion[1] !== "1.18.4" || elixirRuntimeMajor !== "27" || mixVersion[1] !== "1.18.4" ||
      hexVersion !== "2.6.0" || hexElixirVersion !== "1.18.4" || hexOtp !== "27.3.4.13") {
    throw new Error("installed Elixir/Mix/Hex runtime identity differs from D-35");
  }
  return {
    elixirVersion: elixirVersion[1],
    otpMajor: elixirRuntimeMajor,
    mixVersion: mixVersion[1],
    hexVersion,
    hexOtp,
  };
}

const sha256 = (value) => createHash("sha256").update(value).digest("hex");
const sha256File = (file) => sha256(fs.readFileSync(file));

function parseMixLock(raw) {
  if (typeof raw !== "string" || !raw.startsWith("%{\n") || !raw.endsWith("}\n")) throw new Error("malformed Mix lock file");
  const rows = [];
  for (const line of raw.split("\n")) {
    const name = line.match(/^  "([^\"]+)":/);
    if (name) rows.push({ name: name[1], line });
  }
  if (!rows.length || new Set(rows.map((row) => row.name)).size !== rows.length) throw new Error("lock package list is empty or duplicated");
  return rows;
}

function expectedLockLine(name, line) {
  if (name !== "swoosh" && name !== "idna") return line;
  const pin = RELEASE_PINS[name];
  const prefix = line.match(new RegExp(`(\\{:hex, :${name}, )"[^\\"]+", "[a-f0-9]{64}",`));
  const suffix = line.match(/, "hexpm", "[a-f0-9]{64}"\},$/);
  if (!prefix || !suffix) throw new Error(`${name} lock tuple is malformed`);
  let updated = line.replace(prefix[0], `${prefix[1]}"${pin.version}", "${pin.inner}",`)
    .replace(suffix[0], `, "hexpm", "${pin.outer}"},`);
  if (name === "swoosh") {
    const oldBound = ':idna, ">= 6.0.0 and < 8.0.0"';
    if (updated.split(oldBound).length !== 2) throw new Error("Swoosh idna dependency bound is missing or ambiguous");
    updated = updated.replace(oldBound, ':idna, ">= 6.0.0 and < 9.0.0"');
  }
  return updated;
}

function transformLock(raw) {
  const before = parseMixLock(raw);
  const counts = { swoosh: 0, idna: 0 };
  const afterText = raw.split("\n").map((line) => {
    const name = line.match(/^  "([^\"]+)":/)?.[1];
    if (name === "swoosh" || name === "idna") counts[name]++;
    return name ? expectedLockLine(name, line) : line;
  }).join("\n");
  if (counts.swoosh !== 1 || counts.idna !== 1) throw new Error("lock must contain exactly one Swoosh and idna row");
  const after = parseMixLock(afterText);
  if (before.length !== after.length || before.some((row, index) => row.name !== after[index].name ||
      after[index].line !== expectedLockLine(row.name, row.line))) throw new Error("lock graph changed beyond the approved two package rows");
  return Buffer.from(afterText);
}

function verifyFiveLockSet(inputs) {
  if (!Array.isArray(inputs) || inputs.length !== LOCK_PINS.length ||
      new Set(inputs.map((row) => row.file)).size !== LOCK_PINS.length) throw new Error("exactly five unique lock inputs are required");
  const byFile = new Map(inputs.map((row) => [row.file, row]));
  if (byFile.size !== LOCK_PINS.length || LOCK_PINS.some((pin) => !byFile.has(pin.file))) throw new Error("lock workspace set differs from the approved graph");
  return LOCK_PINS.map((pin) => {
    const row = byFile.get(pin.file);
    const bytes = Buffer.from(row.bytes);
    if (row.originalOid !== pin.originalOid || row.originalHash !== pin.originalHash || row.finalHash !== pin.finalHash ||
        sha256(bytes) !== pin.originalHash) throw new Error(`sealed original input mismatch: ${pin.file}`);
    const output = transformLock(bytes.toString("utf8"));
    if (sha256(output) !== pin.finalHash) throw new Error(`transformed lock differs from pinned output: ${pin.file}`);
    return { ...pin, bytes, output };
  });
}

function readPinnedLockInputs() {
  if (git(["show", "-s", "--format=%T", BASE_COMMIT]) !== BASE_TREE) throw new Error("D-34 base tree pin changed");
  const inputs = LOCK_PINS.map((pin) => {
    if (git(["rev-parse", `${BASE_COMMIT}:${pin.file}`]) !== pin.originalOid) throw new Error(`base lock object changed: ${pin.file}`);
    const blob = spawnSync("git", ["cat-file", "blob", pin.originalOid], { cwd: OWNER_ROOT, encoding: null, timeout: 15_000 });
    if (blob.error || blob.status !== 0) throw new Error(`base lock blob unavailable: ${pin.file}`);
    if (sha256(blob.stdout) !== pin.originalHash || sha256File(path.join(OWNER_ROOT, pin.file)) !== pin.originalHash) {
      throw new Error(`owner/base lock input hash mismatch: ${pin.file}`);
    }
    return { ...pin, bytes: blob.stdout };
  });
  return verifyFiveLockSet(inputs);
}

function hexRequirementEquivalent(left, right) {
  if (typeof left !== "string" || typeof right !== "string" || !left.length || !right.length || !fs.existsSync(HEX_EBIN)) {
    throw new Error("installed Hex semantic comparator inputs or archive are unavailable");
  }
  const script = [
    "requirements = System.argv()",
    "constraints = Enum.map(requirements, fn requirement -> case Hex.Solver.Requirement.to_constraint(requirement) do {:ok, term} -> term; _ -> raise ArgumentError end end)",
    "IO.puts(if Enum.uniq(constraints) |> length() == 1, do: \"EQUAL\", else: \"DIFFERENT\")",
  ].join("; ");
  const pathValue = `${path.dirname(TOOLCHAIN.elixir)}:${TOOLCHAIN.otpBin}:/usr/bin:/bin`;
  const result = spawnSync(TOOLCHAIN.elixir, ["-pa", HEX_EBIN, "-e", script, "--", left, right], {
    cwd: OWNER_ROOT, encoding: "utf8", timeout: 15_000,
    env: { ...process.env, PATH: pathValue, HEX_OFFLINE: "1", ERL_FLAGS: "+S 2:2 +A 1", LANG: "C", LC_ALL: "C" },
    maxBuffer: 1024 * 1024,
  });
  if (result.error || result.status !== 0 || !["EQUAL", "DIFFERENT"].includes(result.stdout.trim())) {
    throw new Error(`installed Hex requirement parser failed: ${result.stderr || result.error || result.stdout}`);
  }
  return result.stdout.trim() === "EQUAL";
}

function verifySwooshRequirement(inputs, releaseMaterials) {
  const metadata = releaseMaterials.find((row) => row.name === "swoosh")?.metadata;
  const idna = metadata?.requirements?.idna;
  if (!idna || idna.requirement !== ">= 6.0.0 and < 9.0.0" || idna.optional !== false) {
    throw new Error("authenticated Swoosh metadata lacks the exact idna graph edge");
  }
  for (const lock of inputs) {
    const lines = lock.output.toString("utf8").split("\n").filter((line) => /^  "swoosh":/.test(line));
    if (lines.length !== 1) throw new Error(`Swoosh lock row missing or duplicated: ${lock.file}`);
    const edges = [...lines[0].matchAll(/\{:idna, "([^"]+)", \[hex: :idna, repo: "([^"]+)", optional: (true|false)\]\}/g)];
    if (edges.length !== 1 || edges[0][2] !== "hexpm" || edges[0][3] !== "false" ||
        !hexRequirementEquivalent(edges[0][1], idna.requirement)) {
      throw new Error(`Swoosh idna edge differs semantically or structurally in ${lock.file}`);
    }
  }
  return { workspaces: inputs.length, repo: "hexpm", package: "idna", app: "idna", optional: false,
    requirement: idna.requirement, comparator: "Hex.Solver.Requirement.to_constraint/1" };
}

function validateReleaseMetadata({ name, metadata, metadataUrl, effectiveUrl, status = 200 }) {
  const release = RELEASE_PINS[name];
  const expectedUrl = RELEASE_URLS[`${name}:metadata`];
  if (!release || metadataUrl !== expectedUrl || effectiveUrl !== expectedUrl || status !== 200) {
    throw new Error(`${name} metadata origin or HTTP status differs from the exact D-35 source`);
  }
  const raw = Buffer.isBuffer(metadata) ? metadata : Buffer.from(String(metadata));
  let parsed;
  try { parsed = JSON.parse(raw.toString("utf8")); } catch { throw new Error(`${name} official release metadata is not valid JSON`); }
  if (!parsed || parsed.version !== release.version || (parsed.name && parsed.name !== name)) throw new Error(`${name} release identity differs from the approved pin`);
  if (name === "swoosh") {
    const idna = parsed.requirements?.idna;
    if (!idna || idna.requirement !== ">= 6.0.0 and < 9.0.0" || idna.optional !== false) {
      throw new Error("Swoosh release metadata does not declare the exact required idna edge");
    }
  }
  if (parsed.checksum && ![release.inner, release.outer].includes(String(parsed.checksum).toLowerCase())) {
    throw new Error(`${name} metadata checksum is outside the approved release pin`);
  }
  return { name, version: release.version, metadataUrl, effectiveUrl, status, rawSha256: sha256(raw),
    declaredChecksum: parsed.checksum ?? null, requirements: parsed.requirements ?? {} };
}

function validateArchiveDigestProof({ name, archiveUrl, effectiveUrl, status = 200, outerSha256, innerSha256 }) {
  const release = RELEASE_PINS[name];
  const expectedUrl = RELEASE_URLS[`${name}:archive`];
  if (!release || archiveUrl !== expectedUrl || effectiveUrl !== expectedUrl || status !== 200) {
    throw new Error(`${name} archive origin or HTTP status differs from the exact D-35 source`);
  }
  if (outerSha256 !== release.outer || innerSha256 !== release.inner) {
    throw new Error(`${name} archive inner/outer checksums differ from the approved release pin`);
  }
  return { name, archiveUrl, effectiveUrl, status, innerSha256, outerSha256 };
}

function inspectOfficialArchive(name, archiveBytes, url = RELEASE_URLS[`${name}:archive`]) {
  const release = RELEASE_PINS[name];
  if (!release || url !== RELEASE_URLS[`${name}:archive`]) throw new Error(`${name} archive URL is outside D-35`);
  const bytes = Buffer.from(archiveBytes);
  const outerSha256 = sha256(bytes);
  if (outerSha256 !== release.outer) throw new Error(`${name} archive outer checksum does not match D-35`);
  const envelope = readTarMembers(bytes, `${name} Hex envelope`);
  const expected = ["CHECKSUM", "VERSION", "contents.tar.gz", "metadata.config"].sort();
  if (JSON.stringify([...envelope.keys()].sort()) !== JSON.stringify(expected)) throw new Error(`${name} Hex archive envelope has unexpected members`);
  const version = envelope.get("VERSION").data;
  const metadata = envelope.get("metadata.config").data;
  const compressed = envelope.get("contents.tar.gz").data;
  if (!version.equals(Buffer.from("3"))) throw new Error(`${name} Hex archive version is unsupported`);
  const innerSha256 = sha256(Buffer.concat([version, metadata, compressed]));
  const checkFile = envelope.get("CHECKSUM").data.toString("ascii").trim().toLowerCase();
  if (checkFile !== innerSha256 || innerSha256 !== release.inner) throw new Error(`${name} archive inner checksum does not match D-35`);
  const contents = gunzipSync(compressed, { maxOutputLength: 128 * 1024 * 1024 });
  readTarMembers(contents, `${name} package contents`);
  return validateArchiveDigestProof({ name, archiveUrl: url, effectiveUrl: url, outerSha256, innerSha256 });
}

function readTarMembers(raw, label = "tar") {
  const bytes = Buffer.from(raw);
  const members = new Map();
  let offset = 0;
  let zeroBlocks = 0;
  const field = (header, start, length) => header.subarray(start, start + length).toString("utf8").replace(/\0.*$/s, "").trim();
  const octal = (header, start, length, name) => {
    const value = field(header, start, length).replace(/^0+/, "") || "0";
    if (!/^[0-7]+$/.test(value)) throw new Error(`${label}: invalid octal ${name}`);
    const parsed = Number.parseInt(value, 8);
    if (!Number.isSafeInteger(parsed) || parsed < 0) throw new Error(`${label}: unsafe ${name}`);
    return parsed;
  };
  while (offset + 512 <= bytes.length) {
    const header = bytes.subarray(offset, offset + 512);
    if (header.every((byte) => byte === 0)) {
      zeroBlocks++;
      offset += 512;
      if (zeroBlocks >= 2) {
        if (bytes.subarray(offset).some((byte) => byte !== 0)) throw new Error(`${label}: nonzero trailing bytes`);
        return members;
      }
      continue;
    }
    if (zeroBlocks) throw new Error(`${label}: single zero block before member`);
    const expectedChecksum = octal(header, 148, 8, "header checksum");
    let actualChecksum = 0;
    for (let index = 0; index < 512; index++) actualChecksum += index >= 148 && index < 156 ? 32 : header[index];
    if (expectedChecksum !== actualChecksum) throw new Error(`${label}: header checksum mismatch`);
    const name = field(header, 0, 100);
    const prefix = field(header, 345, 155);
    const rawName = prefix ? `${prefix}/${name}` : name;
    const memberName = rawName.replace(/\/$/, "");
    if (!memberName || memberName.startsWith("/") || memberName.includes("\\") ||
        memberName.split("/").some((part) => part === ".." || part === "" || part === ".")) {
      throw new Error(`${label}: unsafe member path`);
    }
    const typeFlag = header[156] === 0 ? "0" : String.fromCharCode(header[156]);
    if (typeFlag !== "0" && typeFlag !== "5") throw new Error(`${label}: links and special member types are forbidden`);
    if (members.has(memberName)) throw new Error(`${label}: duplicate member ${memberName}`);
    const mode = octal(header, 100, 8, "mode");
    const size = octal(header, 124, 12, "size");
    const dataStart = offset + 512;
    const dataEnd = dataStart + size;
    const paddedEnd = dataStart + Math.ceil(size / 512) * 512;
    if (dataEnd > bytes.length || paddedEnd > bytes.length) throw new Error(`${label}: truncated member data`);
    if (bytes.subarray(dataEnd, paddedEnd).some((byte) => byte !== 0)) throw new Error(`${label}: nonzero member padding`);
    if (typeFlag === "5" && size !== 0) throw new Error(`${label}: directory contains data`);
    members.set(memberName, { type: typeFlag === "5" ? "directory" : "file", mode,
      data: bytes.subarray(dataStart, dataEnd) });
    offset = paddedEnd;
  }
  throw new Error(`${label}: missing two-block terminator`);
}

function fetchOfficialFile(url, target) {
  if (!/^https:\/\/(hex\.pm|repo\.hex\.pm)\//.test(url)) throw new Error("release request URL is outside official D-35 hosts");
  if (fs.existsSync(target)) throw new Error(`release request target already exists; no retry permitted: ${target}`);
  fs.mkdirSync(path.dirname(target), { recursive: true, mode: 0o700 });
  const result = spawnSync("curl", ["--silent", "--show-error", "--fail", "--max-time", "20", "--max-redirs", "0",
    "--proto", "=https", "--output", target, "--write-out", "%{http_code}\n%{url_effective}\n", url], {
    cwd: OWNER_ROOT, encoding: "utf8", timeout: 25_000, maxBuffer: 4096,
  });
  const lines = result.stdout.trim().split("\n");
  if (result.error || result.status !== 0 || lines.length !== 2 || lines[0] !== "200" || lines[1] !== url) {
    throw new Error(`single official release request failed or redirected: ${url}`);
  }
  const stat = fs.lstatSync(target);
  if (!stat.isFile() || stat.isSymbolicLink() || stat.nlink !== 1) throw new Error(`downloaded release input is not a private regular file: ${target}`);
  return { status: Number(lines[0]), effectiveUrl: lines[1], bytes: fs.readFileSync(target), path: target };
}

function acquireReleaseMaterials(io = {}) {
  if (io.fixture && Array.isArray(io.releaseProofs)) {
    if (io.releaseProofs.length !== 2) throw new Error("fixture release proof set must contain both approved packages");
    return io.releaseProofs.map((proof) => {
      const metadata = validateReleaseMetadata({ name: proof.name, metadata: proof.metadata,
        metadataUrl: proof.metadataUrl, effectiveUrl: proof.metadataEffectiveUrl, status: proof.status });
      const archive = validateArchiveDigestProof({ name: proof.name, archiveUrl: proof.archiveUrl,
        effectiveUrl: proof.archiveEffectiveUrl, status: proof.status,
        outerSha256: proof.outerSha256, innerSha256: proof.innerSha256 });
      return { name: proof.name, metadata, archive };
    });
  }
  assertOwnedRoot(io.evidence, PREFLIGHT_ROOT);
  const results = [];
  for (const name of ["swoosh", "idna"]) {
    const release = RELEASE_PINS[name];
    const metadataUrl = RELEASE_URLS[`${name}:metadata`];
    const metadataTarget = path.join(PREFLIGHT_ROOT, "official-release-inputs", `${name}-${release.version}.json`);
    const metadataResponse = fetchOfficialFile(metadataUrl, metadataTarget);
    const metadata = validateReleaseMetadata({ name, metadata: metadataResponse.bytes, metadataUrl,
      effectiveUrl: metadataResponse.effectiveUrl, status: metadataResponse.status });

    const archiveUrl = RELEASE_URLS[`${name}:archive`];
    const ownerArchive = path.join(os.homedir(), ".hex", "packages", "hexpm", `${name}-${release.version}.tar`);
    let archiveBytes;
    let archiveOrigin;
    let archivePath;
    if (fs.existsSync(ownerArchive)) {
      const stat = fs.lstatSync(ownerArchive);
      if (!stat.isFile() || stat.isSymbolicLink() || stat.nlink !== 1) throw new Error(`local ${name} archive is not a single regular file`);
      archiveBytes = fs.readFileSync(ownerArchive);
      archiveOrigin = { status: 200, effectiveUrl: archiveUrl, origin: "authenticated local checksum" };
    } else {
      const target = path.join(PREFLIGHT_ROOT, "official-release-inputs", `${name}-${release.version}.tar`);
      const response = fetchOfficialFile(archiveUrl, target);
      archiveBytes = response.bytes;
      archivePath = response.path;
      archiveOrigin = { status: response.status, effectiveUrl: response.effectiveUrl, origin: "exact official HTTPS URL" };
    }
    const archive = inspectOfficialArchive(name, archiveBytes, archiveUrl);
    results.push({ name, metadata, archive: { ...archive, ...archiveOrigin, path: archivePath ?? ownerArchive } });
  }
  return results;
}

function releaseFixtureProofs() {
  return [
    {
      name: "swoosh", version: RELEASE_PINS.swoosh.version,
      metadata: JSON.stringify({ name: "swoosh", version: RELEASE_PINS.swoosh.version, checksum: RELEASE_PINS.swoosh.outer,
        requirements: { idna: { requirement: ">= 6.0.0 and < 9.0.0", optional: false } } }),
      metadataUrl: RELEASE_URLS["swoosh:metadata"], metadataEffectiveUrl: RELEASE_URLS["swoosh:metadata"], status: 200,
      archiveUrl: RELEASE_URLS["swoosh:archive"], archiveEffectiveUrl: RELEASE_URLS["swoosh:archive"],
      outerSha256: RELEASE_PINS.swoosh.outer, innerSha256: RELEASE_PINS.swoosh.inner,
    },
    {
      name: "idna", version: RELEASE_PINS.idna.version,
      metadata: JSON.stringify({ name: "idna", version: RELEASE_PINS.idna.version, checksum: RELEASE_PINS.idna.outer }),
      metadataUrl: RELEASE_URLS["idna:metadata"], metadataEffectiveUrl: RELEASE_URLS["idna:metadata"], status: 200,
      archiveUrl: RELEASE_URLS["idna:archive"], archiveEffectiveUrl: RELEASE_URLS["idna:archive"],
      outerSha256: RELEASE_PINS.idna.outer, innerSha256: RELEASE_PINS.idna.inner,
    },
  ];
}

function lockRegistryRows(lockRoot) {
  const paths = LOCK_PINS.map((pin) => path.join(lockRoot, pin.file));
  for (const [index, pin] of LOCK_PINS.entries()) {
    if (!fs.existsSync(paths[index]) || sha256File(paths[index]) !== pin.finalHash) throw new Error(`pre-fetch lock output identity failed: ${pin.file}`);
  }
  const script = String.raw`
args = System.argv()
Enum.each(Enum.chunk_every(args, 2), fn [workspace, path] ->
  {lock, _binding} = path |> File.read!() |> Code.eval_string()
  rows = Enum.flat_map(lock, fn {app, tuple} ->
    case tuple do
      {:hex, package, version, inner, _managers, dependencies, repo, outer} ->
        need = fn value -> if is_binary(value), do: value, else: to_string(value) end
        deps = dependencies |> Enum.map(fn {depApp, requirement, options} ->
          depPackage = Keyword.get(options, :hex, depApp)
          depRepo = Keyword.get(options, :repo) || "hexpm"
          optional = Keyword.get(options, :optional, false)
          [depRepo, depPackage, depApp, requirement, optional]
          |> Enum.map(&(need.(&1) |> Base.encode64()))
          |> Enum.join(",")
        end) |> Enum.sort() |> Enum.join(";")
        [["PKG", workspace, need.(package), need.(app), need.(version), need.(inner), need.(outer), need.(repo), deps]
          |> Enum.join("\t")]
      _ -> []
    end
  end)
  Enum.each(rows, &IO.puts/1)
end)
IO.puts("LOCKS PASS")
`;
  const args = ["-e", script, "--", ...LOCK_WORKSPACES.flatMap((workspace, index) => [workspace, paths[index]])];
  const pathValue = `${path.dirname(TOOLCHAIN.elixir)}:${TOOLCHAIN.otpBin}:/usr/bin:/bin`;
  const result = spawnSync(TOOLCHAIN.elixir, args, { cwd: OWNER_ROOT, encoding: "utf8", timeout: 20_000,
    maxBuffer: 2 * 1024 * 1024, env: { ...process.env, PATH: pathValue, HOME: ROUTE_ROOT, HEX_OFFLINE: "1",
      ERL_FLAGS: "+S 2:2 +A 1", LANG: "C", LC_ALL: "C" } });
  if (result.error || result.status !== 0) throw new Error(`installed Elixir lock parser failed: ${result.stderr || result.error}`);
  const lines = result.stdout.trim().split("\n");
  if (lines.at(-1) !== "LOCKS PASS") throw new Error("installed Elixir lock parser lacks terminal success");
  const workspaceRows = [];
  for (const line of lines.slice(0, -1)) {
    const fields = line.split("\t");
    if (fields.length !== 9 || fields[0] !== "PKG") throw new Error("installed Elixir lock parser emitted a malformed package row");
    const [, workspace, name, app, version, inner, outer, repo, dependencies] = fields;
    if (!LOCK_WORKSPACES.includes(workspace) || !/^[a-f0-9]{64}$/.test(inner) || !/^[a-f0-9]{64}$/.test(outer) || repo !== "hexpm") {
      throw new Error("Hex lock row has invalid workspace, checksum, or repo identity");
    }
    workspaceRows.push({ workspace, name, app, version, inner, outer, repo, dependencies });
  }
  if (workspaceRows.length !== 282) throw new Error(`five lock outputs contain ${workspaceRows.length} workspace entries, expected 282`);
  const unique = new Map();
  for (const row of workspaceRows) {
    const key = `${row.name}@${row.version}`;
    const receipt = { name: row.name, version: row.version, inner: row.inner, outer: row.outer, dependencies: row.dependencies };
    if (unique.has(key) && JSON.stringify(unique.get(key)) !== JSON.stringify(receipt)) throw new Error(`lock workspaces disagree on ${key}`);
    unique.set(key, receipt);
  }
  const rows = [...unique.values()].sort((a, b) => `${a.name}@${a.version}`.localeCompare(`${b.name}@${b.version}`));
  if (rows.length !== 124) throw new Error(`five lock outputs contain ${rows.length} unique releases, expected 124`);
  for (const name of ["swoosh", "idna"]) {
    const expected = RELEASE_PINS[name];
    const matches = rows.filter((row) => row.name === name);
    if (matches.length !== 1 || matches[0].version !== expected.version || matches[0].inner !== expected.inner || matches[0].outer !== expected.outer) {
      throw new Error(`lock release record differs from D-34: ${name}`);
    }
  }
  return { workspaceEntries: workspaceRows.length, rows };
}

function registryProbeScript() {
  return String.raw`
defmodule Phase184RegistryProbe do
  def need(true, _), do: :ok
  def need(false, message), do: raise(ArgumentError, message)
  def decode_dependencies(""), do: []
  def decode_dependencies(encoded) do
    encoded |> String.split(";", trim: true) |> Enum.map(fn row ->
      [repo, package, app, requirement, optional] = row |> String.split(",") |> Enum.map(&Base.decode64!/1)
      {repo, package, app, requirement, optional == "true"}
    end) |> Enum.sort()
  end
  def main do
    [mode, cache_path, expected_url | encoded] = System.argv()
    rows = Enum.map(encoded, fn row ->
      [name, version, inner, outer, dependencies] = String.split(row, "|", parts: 5)
      %{name: name, version: version, inner: inner, outer: outer, dependencies: dependencies}
    end)
    tid = case mode do
      "inspect" ->
        {:ok, table} = Hex.Registry.Server.read_cache(cache_path)
        table
      "prefetch" ->
        need(Hex.State.fetch!(:offline) == true, "effective Hex offline mode is not enabled")
        need(Path.expand(cache_path) == Path.join(Path.expand(Hex.State.fetch!(:cache_home)), "cache.bin"), "effective cache path differs")
        need(Hex.Repo.get_repo("hexpm").url == expected_url, "effective Hex repo URL differs")
        :ok = Hex.Registry.Server.open(check_version: false)
        :ok = Hex.Registry.Server.prefetch(Enum.map(rows, fn row -> {"hexpm", row.name} end))
        :sys.get_state(Process.whereis(Hex.Registry.Server)).ets
      other -> raise ArgumentError, "unsupported registry mode #{other}"
    end
    need(:ets.lookup(tid, :version) == [{:version, 5}], "registry schema is not 5")
    need(:ets.lookup(tid, {:repo, "hexpm"}) == [{{:repo, "hexpm"}, expected_url}], "cached repo URL mismatch")
    checked = Enum.map(rows, fn row ->
      versions = case :ets.lookup(tid, {:versions, "hexpm", row.name}) do [{_, value}] -> value; [] -> [] end
      need(row.version in versions, "missing release #{row.name}@#{row.version}")
      need(:ets.lookup(tid, {:inner_checksum, "hexpm", row.name, row.version}) == [{{:inner_checksum, "hexpm", row.name, row.version}, row.inner}], "inner checksum mismatch")
      need(:ets.lookup(tid, {:outer_checksum, "hexpm", row.name, row.version}) == [{{:outer_checksum, "hexpm", row.name, row.version}, row.outer}], "outer checksum mismatch")
      actual = case :ets.lookup(tid, {:deps, "hexpm", row.name, row.version}) do [{_, value}] -> Enum.sort(value); [] -> :missing end
      need(actual == decode_dependencies(row.dependencies), "dependency metadata mismatch")
      row
    end)
    repo = :ets.lookup(tid, {:repo, "hexpm"}) |> hd() |> elem(1)
    IO.puts(["META", "5", Base.encode64(repo), Integer.to_string(length(checked))] |> Enum.join("\t"))
    Enum.each(checked, fn row -> IO.puts(["REC", row.name, row.version, row.inner, row.outer, row.dependencies] |> Enum.join("\t")) end)
    IO.puts("REGISTRY PASS")
  end
end
Phase184RegistryProbe.main()
`;
}

function runRegistryProbe(mode, cachePath, rows) {
  const records = rows.map((row) => [row.name, row.version, row.inner, row.outer, row.dependencies].join("|"));
  const cacheHome = path.dirname(cachePath);
  const privateMix = path.join(ROUTE_ROOT, "cache/mix");
  const privateTemp = path.join(ROUTE_ROOT, "tmp");
  for (const directory of [privateMix, privateTemp, path.join(ROUTE_ROOT, "config")]) fs.mkdirSync(directory, { recursive: true, mode: 0o700 });
  const pathValue = `${path.dirname(TOOLCHAIN.elixir)}:${TOOLCHAIN.otpBin}:/usr/bin:/bin`;
  const env = { ...process.env, PATH: pathValue, HOME: ROUTE_ROOT, HEX_HOME: cacheHome, MIX_HOME: privateMix,
    HEX_OFFLINE: "1", XDG_CONFIG_HOME: path.join(ROUTE_ROOT, "config"), TMPDIR: privateTemp,
    ERL_FLAGS: "+S 2:2 +A 1", LANG: "C", LC_ALL: "C" };
  const args = ["-pa", HEX_EBIN, "-e", registryProbeScript(), "--", mode, cachePath, HEX_REPO_URL, ...records];
  const result = spawnSync(TOOLCHAIN.elixir, args, { cwd: OWNER_ROOT, encoding: "utf8", timeout: 60_000,
    maxBuffer: 4 * 1024 * 1024, env });
  if (result.error || result.status !== 0) throw new Error(`offline Hex ${mode} probe failed: ${result.stderr || result.error || result.status}`);
  const lines = result.stdout.trim().split("\n");
  if (lines.at(-1) !== "REGISTRY PASS") throw new Error(`offline Hex ${mode} probe lacks complete terminal output`);
  const metaFields = lines[0]?.split("\t");
  if (metaFields?.length !== 4 || metaFields[0] !== "META") throw new Error(`offline Hex ${mode} metadata output is malformed`);
  const recordsOut = lines.slice(1, -1).map((line) => {
    const fields = line.split("\t");
    if (fields.length !== 6 || fields[0] !== "REC") throw new Error(`offline Hex ${mode} record output is malformed`);
    const [, name, version, inner, outer, dependencies] = fields;
    return { name, version, inner, outer, dependencies };
  });
  return { schema: Number(metaFields[1]), repoUrl: Buffer.from(metaFields[2], "base64").toString("utf8"),
    recordsChecked: Number(metaFields[3]), records: recordsOut, mode, stdoutSha256: sha256(result.stdout), stderrSha256: sha256(result.stderr) };
}

function prefetchStage(evidence, io = {}) {
  if (evidence.firstStop) throw new Error("route already stopped; cache/prefetch stage cannot be retried");
  if (evidence.effectAttempts?.lockPreparation?.state !== "passed") throw new Error("prefetch requires the passing D-34 lock preparation receipt");
  if (evidence.effectCounters.cacheStage !== 0 || evidence.effectCounters.offlinePrefetch !== 0) throw new Error("cache/prefetch one-shot counter was already consumed");
  if (!io.fixture) {
    assertOwnedRoot(evidence, ROUTE_ROOT);
    assertOwnedRoot(evidence, PREFLIGHT_ROOT);
    assertOwnedRoot(evidence, SCRATCH_ROOT);
  }
  const startedAt = new Date().toISOString();
  evidence.effectCounters.cacheStage = 1;
  evidence.effectAttempts = evidence.effectAttempts ?? {};
  evidence.effectAttempts.cacheStage = { attempt: 1, reservedAt: startedAt, state: "reserved" };
  (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
  try {
    const lockRoot = io.scratchRoot ?? SCRATCH_ROOT;
    const graph = lockRegistryRows(lockRoot);
    let cacheProof;
    let inspect;
    let prefetch;
    let cacheCopy;
    if (io.fixture) {
      cacheProof = io.cacheProof;
      inspect = io.registryReceipts?.inspect;
      validateCacheCopyProof(cacheProof);
      validateRegistryReceipt(inspect, graph.rows);
      evidence.effectAttempts.cacheStage = { attempt: 1, reservedAt: startedAt, completedAt: new Date().toISOString(), state: "passed", fixture: true };
      evidence.effectCounters.offlinePrefetch = 1;
      evidence.effectAttempts.offlinePrefetch = { attempt: 1, reservedAt: new Date().toISOString(), state: "reserved", fixture: true };
      (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
      prefetch = io.registryReceipts?.prefetch;
      validateRegistryReceipt(prefetch, graph.rows);
      cacheCopy = { path: "synthetic independent mode-0400 cache copy", sha256: cacheProof.copySha256,
        bytes: cacheProof.copyBytes, mode: 0o400, independentInode: true, singleLink: true };
    } else {
      const cacheStat = fs.lstatSync(CACHE_SOURCE);
      if (!cacheStat.isFile() || cacheStat.isSymbolicLink() || cacheStat.nlink !== 1 || fs.realpathSync(CACHE_SOURCE) !== CACHE_SOURCE) {
        throw new Error("owner Hex cache is not an exact single-link regular file");
      }
      const sourceSha = sha256File(CACHE_SOURCE);
      if (cacheStat.size !== CACHE_BYTES || sourceSha !== CACHE_SHA256) throw new Error("owner Hex cache size or digest differs from the authorized pin");
      const inspectReceipt = runRegistryProbe("inspect", CACHE_SOURCE, graph.rows);
      validateRegistryReceipt(inspectReceipt, graph.rows);
      const targetDir = path.join(ROUTE_ROOT, "cache/hex");
      fs.mkdirSync(targetDir, { recursive: true, mode: 0o700 });
      const target = path.join(targetDir, "cache.bin");
      if (fs.existsSync(target)) throw new Error("cache copy target already exists; no retry permitted");
      fs.copyFileSync(CACHE_SOURCE, target, fs.constants.COPYFILE_EXCL);
      fs.chmodSync(target, 0o400);
      const copied = fs.lstatSync(target);
      if (!copied.isFile() || copied.isSymbolicLink() || copied.nlink !== 1 || (copied.mode & 0o777) !== 0o400 ||
          (copied.dev === cacheStat.dev && copied.ino === cacheStat.ino) || sha256File(target) !== sourceSha) {
        throw new Error("route cache copy is not byte-identical, private, and independent");
      }
      cacheProof = { schema: 5, sourceBytes: cacheStat.size, sourceSha256: sourceSha, sourceRepo: "hexpm", sourceUrl: HEX_REPO_URL,
        effectiveRepo: "hexpm", effectiveUrl: HEX_REPO_URL, records: graph.rows.length, uniqueRecords: graph.rows.length,
        workspaceEntries: graph.workspaceEntries, copyBytes: copied.size, copySha256: sha256File(target), offline: true,
        cachePathIsCopy: target !== CACHE_SOURCE, singleLink: copied.nlink === 1,
        independentInode: copied.dev !== cacheStat.dev || copied.ino !== cacheStat.ino };
      validateCacheCopyProof(cacheProof);
      evidence.effectAttempts.cacheStage = { attempt: 1, reservedAt: startedAt, completedAt: new Date().toISOString(), state: "passed" };
      evidence.cachePreflight = { status: "source-and-copy-verified", source: { path: CACHE_SOURCE, bytes: cacheStat.size, sha256: sourceSha,
        device: cacheStat.dev, inode: cacheStat.ino }, copy: { path: target, bytes: copied.size, sha256: cacheProof.copySha256,
        mode: copied.mode & 0o777, nlink: copied.nlink, device: copied.dev, inode: copied.ino },
        registry: inspectReceipt, workspaceEntries: graph.workspaceEntries };
      evidence.effectCounters.offlinePrefetch = 1;
      evidence.effectAttempts.offlinePrefetch = { attempt: 1, reservedAt: new Date().toISOString(), state: "reserved" };
      (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
      prefetch = runRegistryProbe("prefetch", target, graph.rows);
      validateRegistryReceipt(prefetch, graph.rows);
      if (sha256File(target) !== CACHE_SHA256 || sha256File(CACHE_SOURCE) !== CACHE_SHA256) throw new Error("offline prefetch changed the route copy or owner cache bytes");
      const after = fs.lstatSync(CACHE_SOURCE);
      if (after.dev !== cacheStat.dev || after.ino !== cacheStat.ino || after.size !== cacheStat.size) throw new Error("owner cache identity changed during offline prefetch");
      cacheCopy = { path: target, sha256: cacheProof.copySha256, bytes: copied.size, mode: copied.mode & 0o777,
        nlink: copied.nlink, independentInode: true };
    }
    evidence.effectAttempts.offlinePrefetch = { ...evidence.effectAttempts.offlinePrefetch, completedAt: new Date().toISOString(), state: "passed" };
    evidence.cachePreflight = { ...(evidence.cachePreflight ?? {}), status: "passed", cacheProof, cacheCopy,
      requiredRecords: graph.rows.length, workspaceEntries: graph.workspaceEntries, recordsSha256: sha256(JSON.stringify(graph.rows)),
      inspectReceiptSha256: inspect.stdoutSha256, prefetchReceipt: prefetch };
    evidence.stages.preallocation = { status: "passed", checkedAt: new Date().toISOString(),
      lockPreparationCounter: evidence.effectCounters.lockPreparation, cacheStageCounter: evidence.effectCounters.cacheStage,
      offlinePrefetchCounter: evidence.effectCounters.offlinePrefetch };
    (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
    return evidence.cachePreflight;
  } catch (error) {
    stop(evidence, `offline cache/prefetch stopped after a reserved one-shot attempt: ${error.message}`);
    if (evidence.effectAttempts.cacheStage) {
      evidence.effectAttempts.cacheStage.state = evidence.effectAttempts.cacheStage.state === "passed" ? "passed" : "failed";
      evidence.effectAttempts.cacheStage.error = error.message;
    }
    if (evidence.effectAttempts.offlinePrefetch?.state === "reserved") {
      evidence.effectAttempts.offlinePrefetch.state = "failed";
      evidence.effectAttempts.offlinePrefetch.error = error.message;
    }
    (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
    throw error;
  }
}

function validateRegistryReceipt(receipt, expectedRows) {
  if (!receipt || receipt.schema !== 5 || receipt.repoUrl !== HEX_REPO_URL || receipt.recordsChecked !== expectedRows.length ||
      JSON.stringify(receipt.records) !== JSON.stringify(expectedRows)) throw new Error("registry schema, repo, count, or exact release record proof mismatched");
  return true;
}

function validateCacheCopyProof(proof) {
  if (!proof || proof.sourceBytes !== CACHE_BYTES || proof.sourceSha256 !== CACHE_SHA256 || proof.schema !== 5 ||
      proof.sourceRepo !== "hexpm" || proof.sourceUrl !== HEX_REPO_URL || proof.effectiveRepo !== "hexpm" ||
      proof.effectiveUrl !== HEX_REPO_URL || proof.records !== 124 || proof.uniqueRecords !== 124 ||
      proof.workspaceEntries !== 282 || proof.copyBytes !== CACHE_BYTES || proof.copySha256 !== CACHE_SHA256 ||
      proof.offline !== true || proof.cachePathIsCopy !== true || proof.singleLink !== true || proof.independentInode !== true) {
    throw new Error("owner cache, registry schema/records, or independent offline cache copy differs from D-33");
  }
  return true;
}

function writeFiveLocks(inputs, scratchRoot, { fixtureRoot = false } = {}) {
  const root = path.resolve(scratchRoot);
  if (!fixtureRoot && ![SCRATCH_ROOT, PREFLIGHT_ROOT].includes(root)) throw new Error("lock output root is outside the exact authorized scratch roots");
  const rootStat = fs.lstatSync(root);
  if (!rootStat.isDirectory() || rootStat.isSymbolicLink() || fs.realpathSync(root) !== root) throw new Error("lock output root is not a real directory");
  const validated = verifyFiveLockSet(inputs);
  const byFile = new Map(validated.map((row) => [row.file, row]));
  const prepared = [];
  for (const pin of LOCK_PINS) {
    const input = byFile.get(pin.file);
    if (!input || input.originalOid !== pin.originalOid || input.originalHash !== pin.originalHash || input.finalHash !== pin.finalHash ||
        sha256(input.bytes) !== pin.originalHash || sha256(input.output) !== pin.finalHash) throw new Error(`lock input proof mismatch: ${pin.file}`);
    const target = path.resolve(root, pin.file);
    if (!target.startsWith(`${root}${path.sep}`)) throw new Error("lock output escaped scratch root");
    prepared.push({ pin, target, bytes: Buffer.from(input.output) });
  }
  return prepared.map(({ pin, target, bytes }) => {
    fs.mkdirSync(path.dirname(target), { recursive: true, mode: 0o700 });
    fs.writeFileSync(target, bytes, { flag: "wx", mode: 0o400 });
    fs.chmodSync(target, 0o400);
    const stat = fs.lstatSync(target);
    if (!stat.isFile() || stat.isSymbolicLink() || stat.nlink !== 1 || (stat.mode & 0o777) !== 0o400 || !fs.readFileSync(target).equals(bytes)) {
      throw new Error(`lock output custody check failed: ${pin.file}`);
    }
    return { file: pin.file, sha256: sha256(bytes), bytes: stat.size, mode: stat.mode & 0o777 };
  });
}

function git(args) {
  const result = spawnSync("git", args, { cwd: OWNER_ROOT, encoding: "utf8", timeout: 15_000 });
  if (result.error || result.status !== 0) throw new Error(`git ${args[0]} failed: ${result.stderr || result.error}`);
  return result.stdout.trim();
}

function output(command, args, env = {}) {
  const result = spawnSync(command, args, {
    cwd: OWNER_ROOT,
    encoding: "utf8",
    timeout: 15_000,
    env: { ...process.env, ...env },
  });
  if (result.error || result.status !== 0) throw new Error(`${command} ${args.join(" ")} failed: ${result.stderr || result.error}`);
  return result.stdout;
}

function sourceFiles() {
  return [PLAN_FILE, path.join(PHASE_DIR, "184-CONTEXT.md"), __filename, TEST_FILE, REVIEW_FILE, VERIFY_FILE, PATCH_FILE];
}

function sourceSnapshot() {
  return Object.fromEntries(sourceFiles().map((file) => [path.relative(OWNER_ROOT, file), sha256File(file)]));
}

function checkReadiness() {
  const problems = [];
  for (const file of sourceFiles()) if (!fs.existsSync(file)) problems.push(`missing source: ${path.relative(OWNER_ROOT, file)}`);
  if (fs.existsSync(PLAN_FILE) && sha256File(PLAN_FILE) !== PLAN_SHA256) problems.push("plan SHA-256 differs from approved source pin");
  if (fs.existsSync(PATCH_FILE) && sha256File(PATCH_FILE) !== PATCH_SHA256) problems.push("candidate patch SHA-256 differs from approved source pin");
  try {
    if (git(["cat-file", "-t", BASE_COMMIT]) !== "commit") problems.push("base commit is not available locally");
    if (git(["show", "-s", "--format=%T", BASE_COMMIT]) !== BASE_TREE) problems.push("base tree differs from approved pin");
  } catch (error) { problems.push(error.message); }
  try {
    if (!fs.existsSync(TOOLCHAIN.elixir) || !fs.existsSync(TOOLCHAIN.mix)) throw new Error("pinned Elixir/Mix executables are missing");
    const pathValue = `${path.dirname(TOOLCHAIN.elixir)}:${TOOLCHAIN.otpBin}:/usr/bin:/bin`;
    const elixir = output(TOOLCHAIN.elixir, ["--version"], { PATH: pathValue });
    const mix = output(TOOLCHAIN.mix, ["--version"], { PATH: pathValue, HEX_OFFLINE: "1" });
    const hex = output(TOOLCHAIN.mix, ["hex.info"], { PATH: pathValue, HEX_OFFLINE: "1" });
    parseToolchainIdentity({ elixir, mix, hex });
  } catch (error) { problems.push(`toolchain identity: ${error.message}`); }
  try {
    const packageFile = path.join(OWNER_ROOT, "mailglass_admin/node_modules/playwright/package.json");
    const version = JSON.parse(fs.readFileSync(packageFile, "utf8")).version;
    if (version !== "1.65.1") problems.push(`Admin Playwright version is ${version}, expected 1.65.1`);
  } catch (error) { problems.push(`Playwright package: ${error.message}`); }
  try {
    const image = JSON.parse(output("docker", ["image", "inspect", PLAYWRIGHT_IMAGE, "--format", "{{json .}}"]));
    if (!image.Id || image.Id !== "sha256:9136e3eed8fcfb9b5cc675b53efe44ffd2e4789bd5fb73f417ab441c8e87571d") {
      problems.push("local Playwright image identity differs from the observed approved image");
    }
  } catch (error) { problems.push(`local Playwright image: ${error.message}`); }
  for (const selector of LIVE_SELECTORS) if (!ROUTE_HANDLERS[selector]) problems.push(`missing live selector: ${selector}`);
  for (const selector of LIVE_SELECTORS) {
    const recipe = LIVE_EFFECT_RECIPES[selector];
    if (!recipe || recipe.status !== "implemented") problems.push(`${selector} recipe incomplete: ${recipe?.boundary ?? "missing recipe"}`);
  }
  if (Object.keys(COMMANDS).length !== 3 || !COMMANDS.syntax || !COMMANDS.tests || !COMMANDS.selftest) {
    problems.push("candidate-free command recipe is incomplete");
  }
  return { ready: problems.length === 0, problems, planSha256: fs.existsSync(PLAN_FILE) ? sha256File(PLAN_FILE) : null,
    patchSha256: fs.existsSync(PATCH_FILE) ? sha256File(PATCH_FILE) : null, sourceHashes: sourceSnapshotSafe() };
}

function sourceSnapshotSafe() {
  try { return sourceSnapshot(); } catch { return {}; }
}

function newEvidence() {
  return {
    schema: "phase184-14-route-evidence.v1",
    routeId: randomUUID(),
    planSha256: PLAN_SHA256,
    sourceSealSha256: null,
    initializedAt: new Date().toISOString(),
    mode: "live",
    effectCounters: Object.fromEntries(EFFECT_COUNTERS.map((key) => [key, 0])),
    commands: {},
    stages: {},
    firstStop: null,
    terminal: null,
  };
}

function writeJson(file, value) {
  fs.mkdirSync(path.dirname(file), { recursive: true, mode: 0o700 });
  const tmp = `${file}.${process.pid}.tmp`;
  fs.writeFileSync(tmp, `${JSON.stringify(value, null, 2)}\n`, { mode: 0o600, flag: "wx" });
  fs.renameSync(tmp, file);
}

function loadEvidence(file = EVIDENCE_FILE) {
  if (!fs.existsSync(file)) throw new Error("route evidence has not been initialized");
  const evidence = JSON.parse(fs.readFileSync(file, "utf8"));
  if (evidence.schema !== "phase184-14-route-evidence.v1") throw new Error("route evidence schema is invalid");
  return evidence;
}

function verifySeal(sealFile = SEAL_FILE) {
  if (!fs.existsSync(sealFile)) throw new Error("route source seal has not been initialized");
  const seal = JSON.parse(fs.readFileSync(sealFile, "utf8"));
  if (seal.schema !== "phase184-14-source-seal.v1" || seal.planSha256 !== PLAN_SHA256) throw new Error("source seal identity is invalid");
  const current = sourceSnapshot();
  if (JSON.stringify(Object.entries(current).sort()) !== JSON.stringify(Object.entries(seal.files).sort())) {
    throw new Error("source seal no longer matches the plan, route, tests, review gate, verifier, or candidate patch");
  }
  return sha256(fs.readFileSync(sealFile));
}

function sourceSeal() {
  const files = sourceSnapshot();
  const seal = { schema: "phase184-14-source-seal.v1", createdAt: new Date().toISOString(), planSha256: PLAN_SHA256, files };
  writeJson(SEAL_FILE, seal);
  return sha256(fs.readFileSync(SEAL_FILE));
}

function stop(evidence, reason) {
  if (!evidence.firstStop) evidence.firstStop = { at: new Date().toISOString(), reason };
  return evidence.firstStop;
}

function gateStage(evidence, stage) {
  const requirements = {
    "candidate-free": [],
    preallocation: ["candidate-free"],
    local: ["preallocation"],
    hosted: ["local"],
    preview: ["hosted"],
    terminal: [],
  };
  if (!(stage in requirements)) throw new Error(`unknown stage: ${stage}`);
  const missing = requirements[stage].filter((prior) => evidence.stages[prior]?.status !== "passed");
  if (missing.length) throw new Error(`${stage} gate blocked; prerequisite stage missing: ${missing.join(", ")}`);
  return true;
}

function stageAction(selector, evidence = loadEvidence(), io = {}) {
  if (!io.fixture) verifySeal();
  const prerequisites = {
    "prepare-locks": "candidate-free",
    prefetch: "lock-preparation",
    "start-local": "preallocation",
    "run-hosted": "local",
    "run-preview": "hosted",
    finalize: null,
  };
  const prerequisite = prerequisites[selector];
  const prerequisitePassed = prerequisite === "lock-preparation"
    ? evidence.effectAttempts?.lockPreparation?.state === "passed"
    : !prerequisite || evidence.stages[prerequisite]?.status === "passed";
  if (prerequisite && !prerequisitePassed) {
    const reason = `${selector} blocked; ${prerequisite} receipt has not passed`;
    stop(evidence, reason);
    (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
    throw new Error(reason);
  }
  if (selector === "finalize") return finalize(evidence);
  if (selector === "prepare-locks") return prepareLocksStage(evidence, io);
  if (selector === "prefetch") return prefetchStage(evidence, io);
  const reason = `${selector} has no admitted live effect recipe in this controller build; stopping before reservation`;
  stop(evidence, reason);
  (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
  throw new Error(reason);
}

function candidateFreeCommand() {
  return { argv: process.argv.slice(0, 3), cwd: OWNER_ROOT };
}

function readinessHandler() {
  const result = checkReadiness();
  if (result.ready) return result;
  return result;
}

function closePriorCustodyHandler() {
  return closePriorCustody();
}

function prepareRouteHandler() {
  return prepareRoute();
}

function recordCommandHandler(args) {
  if (args.length !== 2) throw new Error("usage: record-command <syntax|tests|selftest> <base64-json>");
  return recordCommand(args[0], args[1]);
}

function selftestHandler() {
  return selftest();
}

function verifyStageHandler(args) {
  if (args.length !== 1) throw new Error("usage: verify-stage <candidate-free|preallocation|local|hosted|terminal>");
  return verifyStage(args[0]);
}

const ROUTE_HANDLERS = Object.freeze({
  "check-readiness": readinessHandler,
  "close-prior-custody": closePriorCustodyHandler,
  "prepare-route": prepareRouteHandler,
  "record-command": recordCommandHandler,
  selftest: selftestHandler,
  "prepare-locks": (_args, io) => stageAction("prepare-locks", io.evidence ?? loadEvidence(), io),
  prefetch: (_args, io) => stageAction("prefetch", io.evidence ?? loadEvidence(), io),
  "start-local": (_args, io) => stageAction("start-local", io.evidence ?? loadEvidence(), io),
  "run-hosted": (_args, io) => stageAction("run-hosted", io.evidence ?? loadEvidence(), io),
  "run-preview": (_args, io) => stageAction("run-preview", io.evidence ?? loadEvidence(), io),
  finalize: (_args, io) => finalize(io.evidence ?? (fs.existsSync(EVIDENCE_FILE) ? loadEvidence() : newEvidence()), io),
  "verify-stage": verifyStageHandler,
});

function selftest() {
  const blocked = newEvidence();
  let blockedMessage = "";
  try { gateStage(blocked, "preallocation"); } catch (error) { blockedMessage = error.message; }
  if (!blockedMessage.includes("candidate-free")) throw new Error("preallocation did not fail closed before candidate-free proof");
  for (const selector of LIVE_SELECTORS) if (!ROUTE_HANDLERS[selector]) throw new Error(`unreachable handler: ${selector}`);
  const accepted = newEvidence();
  for (const stage of ["candidate-free", "preallocation", "local", "hosted", "preview"]) {
    gateStage(accepted, stage);
    accepted.stages[stage] = { status: "passed", fixture: true };
  }
  gateStage(accepted, "terminal");
  for (const value of Object.values(blocked.effectCounters)) if (value !== 0) throw new Error("blocked fixture changed an effect counter");
  for (const value of Object.values(accepted.effectCounters)) if (value !== 0) throw new Error("receipt replay fixture changed an effect counter");
  const fixtureRoot = fs.mkdtempSync(path.join(fs.realpathSync(os.tmpdir()), "mailglass-phase184-14-selftest-"));
  try {
    const fixture = newEvidence();
    fixture.stages["candidate-free"] = { status: "passed", fixture: true };
    let persisted = 0;
    const locks = dispatch("prepare-locks", [], { fixture: true, evidence: fixture, scratchRoot: fixtureRoot,
      releaseProofs: releaseFixtureProofs(),
      persistEvidence: () => { persisted++; } });
    if (locks.outputs.length !== 5 || fixture.effectCounters.lockPreparation !== 1 || persisted !== 2) {
      throw new Error("production prepare-locks selector did not produce one sealed five-lock attempt");
    }
    const graph = lockRegistryRows(fixtureRoot);
    const registryReceipt = { schema: 5, repoUrl: HEX_REPO_URL, recordsChecked: graph.rows.length,
      records: graph.rows, stdoutSha256: "a".repeat(64), stderrSha256: "b".repeat(64) };
    const cacheProof = { schema: 5, sourceBytes: CACHE_BYTES, sourceSha256: CACHE_SHA256, sourceRepo: "hexpm", sourceUrl: HEX_REPO_URL,
      effectiveRepo: "hexpm", effectiveUrl: HEX_REPO_URL, records: 124, uniqueRecords: 124, workspaceEntries: 282,
      copyBytes: CACHE_BYTES, copySha256: CACHE_SHA256, offline: true, cachePathIsCopy: true, singleLink: true, independentInode: true };
    const cache = dispatch("prefetch", [], { fixture: true, evidence: fixture, scratchRoot: fixtureRoot, cacheProof,
      registryReceipts: { inspect: registryReceipt, prefetch: { ...registryReceipt, mode: "prefetch" } },
      persistEvidence: () => { persisted++; } });
    if (cache.status !== "passed" || fixture.effectCounters.lockPreparation !== 1 || fixture.effectCounters.cacheStage !== 1 ||
        fixture.effectCounters.offlinePrefetch !== 1 || fixture.stages.preallocation?.status !== "passed" || persisted < 5) {
      throw new Error("production prefetch selector did not replay the bounded offline receipt sequence");
    }
    return { status: "passed", blockedBeforeInitialization: true, acceptedReceiptReplay: true, lockOutputs: locks.outputs.length,
      uniqueRegistryRecords: graph.rows.length, workspaceEntries: graph.workspaceEntries, offlinePrefetchPassed: true,
      preallocationCounter: fixture.effectCounters, liveHandlers: [...LIVE_SELECTORS] };
  } finally {
    fs.rmSync(fixtureRoot, { recursive: true, force: true });
  }
}

function readDockerInventory() {
  const table = (args, omit = []) => {
    const raw = output("docker", args);
    const rows = raw.split("\n").filter(Boolean).map((line) => JSON.parse(line));
    return rows.map((row) => Object.fromEntries(Object.entries(row).filter(([key]) => !omit.includes(key))))
      .map((row) => JSON.stringify(row)).sort();
  };
  return {
    containers: table(["ps", "-a", "--no-trunc", "--format", "{{json .}}"]),
    networks: table(["network", "ls", "--no-trunc", "--format", "{{json .}}"]),
    images: table(["image", "ls", "-a", "--no-trunc", "--digests", "--format", "{{json .}}"], ["CreatedSince"]),
    volumes: table(["volume", "ls", "--format", "{{json .}}"]),
  };
}

function exactPriorRoot(root, record, expectedNames) {
  const st = fs.lstatSync(root);
  if (!st.isDirectory() || st.isSymbolicLink() || fs.realpathSync(root) !== root ||
      st.dev !== record.dev || st.ino !== record.ino || record.path !== root) {
    throw new Error(`prior root identity mismatch: ${root}`);
  }
  const marker = path.join(root, ".route-owner.json");
  const markerStat = fs.lstatSync(marker);
  if (!markerStat.isFile() || markerStat.isSymbolicLink()) throw new Error(`prior marker is not a regular file: ${root}`);
  const content = JSON.parse(fs.readFileSync(marker, "utf8"));
  if (content.schema !== "phase184-13-owned-root.v1" || content.root !== root || content.nonce !== record.nonce ||
      content.dev !== record.dev || content.ino !== record.ino) throw new Error(`prior marker mismatch: ${root}`);
  const actualNames = fs.readdirSync(root).sort();
  if (JSON.stringify(actualNames) !== JSON.stringify([...expectedNames].sort())) throw new Error(`prior root contents changed: ${root}`);
  for (const name of actualNames.filter((value) => value !== ".route-owner.json")) {
    const entry = path.join(root, name);
    const entryStat = fs.lstatSync(entry);
    if (!entryStat.isDirectory() || entryStat.isSymbolicLink() || fs.readdirSync(entry).length !== 0) {
      throw new Error(`prior root contains a nonempty or non-directory entry: ${entry}`);
    }
  }
  const lsof = spawnSync("lsof", ["+D", root], { encoding: "utf8", timeout: 15_000 });
  validateNoOpenConsumer(lsof, root);
  return { path: root, dev: st.dev, ino: st.ino, nonce: content.nonce, names: actualNames, lsofExit: lsof.status,
    lsofStdoutSha256: sha256(lsof.stdout), lsofStderrSha256: sha256(lsof.stderr) };
}

function validateNoOpenConsumer(result, root) {
  if (!result || result.error || result.status !== 1 || result.stdout !== "" || result.stderr !== "") {
    throw new Error(`prior root has an open or unknown consumer: ${root}`);
  }
  return true;
}

function verifyPriorDockerReceipts(oldDir, custody, inventoryReader = readDockerInventory) {
  const baselineFile = path.join(oldDir, "docker-pre-mutation-baseline.json");
  const closeoutFile = path.join(oldDir, "docker-closeout.json");
  const baselineBytes = fs.readFileSync(baselineFile);
  const closeoutBytes = fs.readFileSync(closeoutFile);
  const baseline = JSON.parse(baselineBytes.toString("utf8"));
  const closeout = JSON.parse(closeoutBytes.toString("utf8"));
  const baselineSha256 = sha256(baselineBytes);
  const closeoutSha256 = sha256(closeoutBytes);
  const docker = custody.docker;
  if (!docker || docker.recordPath !== path.relative(OWNER_ROOT, closeoutFile) || docker.recordSha256 !== closeoutSha256 ||
      closeout.schema !== "phase184-13-docker-closeout.v1" ||
      closeout.baselinePath !== path.relative(OWNER_ROOT, baselineFile) ||
      baseline.schema !== "phase184-13-docker-baseline.v1" ||
      docker.taskResourcesCreated?.length !== 0 || docker.taskResourcesRemoved?.length !== 0 ||
      closeout.images?.baselineSha256 !== baseline.commands?.images?.stdoutSha256 ||
      closeout.containers?.baselineSha256 !== baseline.commands?.containers?.stdoutSha256 ||
      closeout.networks?.baselineSha256 !== baseline.commands?.networks?.stdoutSha256 ||
      closeout.volumes?.baselineSha256 !== baseline.commands?.volumes?.stdoutSha256) {
    throw new Error("184-13 Docker receipt paths, hashes, schema or resource counters do not reconcile");
  }
  const imageCommand = baseline.commands.images;
  if (imageCommand.exitCode !== 0 || typeof imageCommand.stdoutGzipBase64 !== "string") {
    throw new Error("184-13 Docker baseline lacks the full authenticated image rows");
  }
  const imageOutput = gunzipSync(Buffer.from(imageCommand.stdoutGzipBase64, "base64"));
  if (sha256(imageOutput) !== imageCommand.stdoutSha256 || imageOutput.length !== imageCommand.stdoutBytes) {
    throw new Error("184-13 Docker baseline image transcript hash/size mismatch");
  }
  const imageRows = imageOutput.toString("utf8").trim().split("\n").filter(Boolean).map((line) => JSON.parse(line));
  const normalize = (rows) => rows.map((row) => ({
    id: row.ID,
    repository: row.Repository,
    tag: row.Tag,
    digest: row.Digest,
  })).sort((a, b) => JSON.stringify(a).localeCompare(JSON.stringify(b)));
  const normalizedBaseline = normalize(imageRows);
  if (normalizedBaseline.length !== closeout.images.baselineCount) throw new Error("184-13 full baseline image row count differs from closeout");
  const changed = closeout.images.stableChanged ?? [];
  const aliases = changed.map((row) => {
    const beforeRow = normalizedBaseline.find((candidate) => candidate.id === row.id &&
      candidate.repository === row.before?.Repository && candidate.digest === row.before?.Digest);
    const afterRow = normalizedBaseline.find((candidate) => candidate.id === row.id &&
      candidate.repository === row.after?.Repository && candidate.digest === row.after?.Digest);
    return { id: row.id, beforePresent: !!beforeRow, afterPresent: !!afterRow,
      sameBaselineTag: !!beforeRow && !!afterRow && beforeRow.tag === afterRow.tag,
      baselineTags: [beforeRow?.tag ?? null, afterRow?.tag ?? null] };
  });
  if (aliases.length !== 1 || aliases.some((row) => !row.beforePresent || !row.afterPresent || !row.sameBaselineTag)) {
    throw new Error("184-13 alias claim does not match the full baseline row multiset");
  }
  if (closeout.images.currentCount !== closeout.images.baselineCount ||
      closeout.images.addedIds?.length !== 0 || closeout.images.removedIds?.length !== 0) {
    throw new Error("184-13 image counts or identity set drifted");
  }
  const currentRowsPresent = Array.isArray(closeout.images.currentRows) && closeout.images.currentRows.length > 0;
  const disk = closeout.disk;
  const diskObservation = disk && {
    baselineSha256: disk.baselineSha256,
    currentSha256: disk.currentSha256,
    baselineBytes: disk.baselineBytes,
    currentBytes: disk.currentBytes,
    differs: JSON.stringify(disk.changedBefore ?? []) !== JSON.stringify(disk.changedAfter ?? []),
    attribution: disk.attribution ?? "unattributed",
  };
  return {
    baselinePath: path.relative(OWNER_ROOT, baselineFile), baselineSha256,
    closeoutPath: path.relative(OWNER_ROOT, closeoutFile), closeoutSha256,
    imageBaselineSha256: imageCommand.stdoutSha256, baselineImageRows: normalizedBaseline.length,
    aliases, currentRowsPresent, priorCurrentRowsSha256: closeout.images.currentSha256,
    diskObservation,
    currentInventory: inventoryReader(),
  };
}

function inspectRetainedPriorRoot(row, expectedNames) {
  const root = row.path;
  const stat = fs.lstatSync(root);
  const markerPath = path.join(root, ".route-owner.json");
  const markerStat = fs.lstatSync(markerPath);
  const marker = JSON.parse(fs.readFileSync(markerPath, "utf8"));
  const names = fs.readdirSync(root).sort();
  if (!stat.isDirectory() || stat.isSymbolicLink() || fs.realpathSync(root) !== root ||
      !markerStat.isFile() || markerStat.isSymbolicLink() || marker.schema !== "phase184-13-owned-root.v1" ||
      marker.root !== root || marker.dev !== stat.dev || marker.ino !== stat.ino ||
      row.nonceMatch !== true || row.deviceMatch !== true || row.inodeMatch !== true ||
      JSON.stringify(names) !== JSON.stringify([...expectedNames].sort())) {
    throw new Error(`prior root marker, path, identity or contents do not match: ${root}`);
  }
  for (const name of names.filter((entry) => entry !== ".route-owner.json")) {
    const entry = path.join(root, name);
    const child = fs.lstatSync(entry);
    if (!child.isDirectory() || child.isSymbolicLink() || fs.readdirSync(entry).length !== 0) {
      throw new Error(`prior root contains a nonempty or non-directory entry: ${entry}`);
    }
  }
  const lsof = spawnSync("lsof", ["+D", root], { encoding: "utf8", timeout: 15_000 });
  validateNoOpenConsumer(lsof, root);
  return { path: root, dev: stat.dev, ino: stat.ino, nonce: marker.nonce, markerSha256: sha256File(markerPath),
    names, lsofExit: lsof.status, lsofStdoutSha256: sha256(lsof.stdout), lsofStderrSha256: sha256(lsof.stderr), retained: true };
}

function closePriorCustody() {
  if (fs.existsSync(PRIOR_CUSTODY_FILE)) throw new Error("prior custody was already attempted; refusing retry");
  const oldDir = path.join(PHASE_DIR, "184-13-retained");
  const prior = { schema: "phase184-14-prior-custody.v1", checkedAt: new Date().toISOString(), status: "reserved", roots: [], removals: [] };
  writeJson(PRIOR_CUSTODY_FILE, prior);
  try {
    const custodyFile = path.join(oldDir, "terminal-custody.json");
    const custodyBytes = fs.readFileSync(custodyFile);
    const custody = JSON.parse(custodyBytes.toString("utf8"));
    if (custody.schema !== "phase184-13-terminal-custody.v1" || !custody.owner?.allProtectedInputsMatch ||
        !custody.reportPreimages?.allUnchanged || !custody.ownedTempRoots?.allMarkersMatch) {
      throw new Error("184-13 terminal custody is incomplete or unauthenticated");
    }
    prior.terminalCustodySha256 = sha256(custodyBytes);
    prior.docker = verifyPriorDockerReceipts(oldDir, custody);
    const expected = [ROUTE_ROOT.replace("184-14", "184-13"), `${ROUTE_ROOT.replace("184-14", "184-13")}-preflight`, `${ROUTE_ROOT.replace("184-14", "184-13")}-scratch`];
    const rootRows = custody.ownedTempRoots.roots;
    if (rootRows.length !== expected.length || expected.some((root) => !rootRows.some((row) => row.path === root))) {
      throw new Error("184-13 root list differs from the exact authorized cleanup set");
    }
    prior.roots = rootRows.map((row) => {
      const names = row.path.endsWith("phase184-13") ? [".route-owner.json", "attempts", "outputs", "source"] : [".route-owner.json"];
      return inspectRetainedPriorRoot(row, names);
    });
    const currentImageRows = prior.docker.currentInventory.images;
    if (currentImageRows.length !== 237 || !prior.docker.currentRowsPresent || prior.docker.diskObservation?.attribution === "unattributed") {
      prior.status = "blocked";
      prior.reason = `prior Docker evidence cannot independently reconcile historical image rows and disk attribution (current image rows=${currentImageRows.length}; historical full current rows=${prior.docker.currentRowsPresent ? "present" : "missing"}; disk=${prior.docker.diskObservation?.attribution ?? "missing"})`;
      throw new Error(prior.reason);
    }
    const verified = rootRows.map((row) => {
      const names = row.path.endsWith("phase184-13") ? [".route-owner.json", "attempts", "outputs", "source"] : [".route-owner.json"];
      return exactPriorRoot(row.path, row, names);
    });
    const beforeDocker = readDockerInventory();
    if (beforeDocker.containers.some((entry) => expected.some((root) => entry.includes(root)))) {
      throw new Error("a Docker container references an authorized prior route root");
    }
    prior.status = "verified";
    prior.roots = verified;
    prior.dockerBeforeSha256 = sha256(JSON.stringify(beforeDocker));
    writeJson(PRIOR_CUSTODY_FILE, prior);
    for (const row of verified) {
      for (const name of row.names.filter((value) => value !== ".route-owner.json")) {
        const target = path.join(row.path, name);
        prior.removals.push({ path: target, state: "reserved" });
        writeJson(PRIOR_CUSTODY_FILE, prior);
        fs.rmdirSync(target);
        prior.removals[prior.removals.length - 1].state = "removed";
        writeJson(PRIOR_CUSTODY_FILE, prior);
      }
      const marker = path.join(row.path, ".route-owner.json");
      prior.removals.push({ path: marker, state: "reserved" });
      writeJson(PRIOR_CUSTODY_FILE, prior);
      fs.unlinkSync(marker);
      prior.removals[prior.removals.length - 1].state = "removed";
      writeJson(PRIOR_CUSTODY_FILE, prior);
      prior.removals.push({ path: row.path, state: "reserved" });
      writeJson(PRIOR_CUSTODY_FILE, prior);
      fs.rmdirSync(row.path);
      prior.removals[prior.removals.length - 1].state = "removed";
      writeJson(PRIOR_CUSTODY_FILE, prior);
    }
    const afterDocker = readDockerInventory();
    if (JSON.stringify(beforeDocker) !== JSON.stringify(afterDocker)) throw new Error("Docker inventory changed during non-Docker prior-root cleanup");
    if (expected.some((root) => fs.existsSync(root))) throw new Error("authorized 184-13 cleanup did not remove every exact root");
    prior.status = "passed";
    prior.dockerAfterSha256 = sha256(JSON.stringify(afterDocker));
    writeJson(PRIOR_CUSTODY_FILE, prior);
    return prior;
  } catch (error) {
    prior.status = "blocked";
    prior.reason ??= error.message;
    prior.checkedAt = new Date().toISOString();
    writeJson(PRIOR_CUSTODY_FILE, prior);
    const evidence = newEvidence();
    evidence.mode = "pre-initialization-blocked";
    stop(evidence, `prior 184-13 custody blocked before route initialization: ${prior.reason}`);
    evidence.priorCustody = { path: path.relative(OWNER_ROOT, PRIOR_CUSTODY_FILE), sha256: sha256File(PRIOR_CUSTODY_FILE), status: prior.status,
      historicalImageRows: prior.docker?.baselineImageRows ?? null, reportedHistoricalCurrentRows: prior.docker?.currentRowsPresent ?? false,
      currentImageRows: prior.docker?.currentInventory?.images?.length ?? null,
      diskAttribution: prior.docker?.diskObservation?.attribution ?? "unavailable", retainedRoots: prior.roots ?? [] };
    evidence.ownerPreimage = ownerSnapshot();
    evidence.reportPreimages = protectedReportPreimages();
    writeJson(EVIDENCE_FILE, evidence);
    throw error;
  }
}

function ownerSnapshot() {
  const changed = new Set([
    ...git(["diff", "--name-only", "-z", "HEAD"]).split("\0"),
    ...git(["ls-files", "--others", "--exclude-standard", "-z"]).split("\0"),
  ]);
  changed.delete("");
  const paths = {};
  for (const relative of [...changed].sort()) {
    if (isTaskOwnedPath(relative)) continue;
    const full = path.resolve(OWNER_ROOT, relative);
    if (!full.startsWith(`${OWNER_ROOT}${path.sep}`)) throw new Error("owner status path escaped the project root");
    try {
      const st = fs.lstatSync(full);
      const type = st.isSymbolicLink() ? "symlink" : st.isDirectory() ? "directory" : st.isFile() ? "file" : "other";
      paths[relative] = { type, mode: st.mode & 0o777, bytes: st.isFile() ? st.size : null,
        sha256: st.isFile() ? sha256File(full) : null, target: st.isSymbolicLink() ? fs.readlinkSync(full) : null };
    } catch { paths[relative] = { type: "missing" }; }
  }
  const index = git(["rev-parse", "--git-path", "index"]);
  const indexPath = path.resolve(OWNER_ROOT, index);
  return { head: git(["rev-parse", "HEAD"]), porcelainSha256: ownerPorcelainDigest(),
    indexSha256: fs.existsSync(indexPath) ? sha256File(indexPath) : null, paths };
}

function protectedReportPreimages() {
  const reports = [
    ".planning/phases/182-admin-words-and-layout-one-job-first/182-VERIFICATION.md",
    ".planning/phases/183-docs-packaging-and-launch-prep/183-VERIFICATION.md",
    ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-VERIFICATION.md",
    ".planning/REQUIREMENTS.md", ".planning/ROADMAP.md", ".planning/STATE.md", ".planning/state.json",
    ".planning/v2.11-MILESTONE-AUDIT.md",
  ];
  return Object.fromEntries(reports.map((relative) => {
    const full = path.join(OWNER_ROOT, relative);
    return [relative, fs.existsSync(full) ? sha256File(full) : null];
  }));
}

function isTaskOwnedPath(relative) {
  const sources = new Set(sourceFiles().map((file) => path.relative(OWNER_ROOT, file)));
  const generated = new Set([
    ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-route-EVIDENCE.json",
    ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-SUMMARY.md",
    ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-retained/prior-custody.json",
    ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-retained/preinit-checks.json",
    ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-retained/source-seal.json",
    ".planning/phases/184-close-admin-and-docs-browser-evidence-gaps/184-14-retained/terminal-readback-route.json",
  ]);
  return sources.has(relative) || generated.has(relative);
}

function ownerPorcelainDigest() {
  const result = spawnSync("git", ["status", "--porcelain=v1", "-z", "--untracked-files=all"], {
    cwd: OWNER_ROOT, encoding: "utf8", timeout: 15_000,
  });
  if (result.error || result.status !== 0) throw new Error(`git status failed: ${result.stderr || result.error}`);
  return ownerPorcelainDigestFromOutput(result.stdout);
}

function ownerPorcelainDigestFromOutput(output) {
  const tokens = output.split("\0").filter(Boolean);
  const rows = [];
  for (let index = 0; index < tokens.length; index++) {
    const token = tokens[index];
    const status = token.slice(0, 2);
    const currentPath = token.slice(3);
    if (status.includes("R") || status.includes("C")) {
      const previousPath = tokens[++index] ?? "";
      if (!isTaskOwnedPath(currentPath) || !isTaskOwnedPath(previousPath)) rows.push(`${status} ${currentPath}\0${previousPath}`);
    } else if (!isTaskOwnedPath(currentPath)) rows.push(token);
  }
  return sha256(rows.sort().join("\0"));
}

function prepareRoute() {
  if (!fs.existsSync(PRIOR_CUSTODY_FILE)) throw new Error("prior 184-13 custody must pass before fresh route initialization");
  const prior = JSON.parse(fs.readFileSync(PRIOR_CUSTODY_FILE, "utf8"));
  if (prior.status !== "passed") throw new Error("prior 184-13 custody did not pass");
  const readiness = checkReadiness();
  if (!readiness.ready) throw new Error(`readiness blocked: ${readiness.problems.join("; ")}`);
  for (const root of [ROUTE_ROOT, PREFLIGHT_ROOT, SCRATCH_ROOT]) if (fs.existsSync(root)) throw new Error(`fresh route root already exists: ${root}`);
  fs.mkdirSync(RETAINED_DIR, { recursive: true, mode: 0o700 });
  const sealHash = sourceSeal();
  const evidence = newEvidence();
  evidence.sourceSealSha256 = sealHash;
  evidence.ownerPreimage = ownerSnapshot();
  evidence.reportPreimages = protectedReportPreimages();
  evidence.priorCustodySha256 = sha256File(PRIOR_CUSTODY_FILE);
  writeJson(EVIDENCE_FILE, evidence);
  const nonce = randomUUID();
  const created = [];
  for (const root of [ROUTE_ROOT, PREFLIGHT_ROOT, SCRATCH_ROOT]) {
    fs.mkdirSync(root, { mode: 0o700 });
    const st = fs.lstatSync(root);
    writeJson(path.join(root, ".route-owner.json"), {
      schema: "phase184-14-owned-root.v1", root, nonce, dev: st.dev, ino: st.ino, createdAt: new Date().toISOString(),
    });
    created.push({ path: root, dev: st.dev, ino: st.ino, nonce });
  }
  for (const name of ["attempts", "outputs", "source"]) fs.mkdirSync(path.join(ROUTE_ROOT, name), { mode: 0o700 });
  evidence.ownedRoots = created;
  evidence.rootNonce = nonce;
  writeJson(EVIDENCE_FILE, evidence);
  return { status: "initialized", routeId: evidence.routeId, sourceSealSha256: sealHash, roots: created };
}

function assertOwnedRoot(evidence, root) {
  const expected = evidence.ownedRoots?.find((row) => row.path === root);
  if (!expected) throw new Error(`route does not own ${root}`);
  const stat = fs.lstatSync(root);
  if (!stat.isDirectory() || stat.isSymbolicLink() || fs.realpathSync(root) !== root || stat.dev !== expected.dev || stat.ino !== expected.ino) {
    throw new Error(`owned root identity changed: ${root}`);
  }
  const marker = JSON.parse(fs.readFileSync(path.join(root, ".route-owner.json"), "utf8"));
  if (marker.schema !== "phase184-14-owned-root.v1" || marker.root !== root || marker.nonce !== evidence.rootNonce ||
      marker.dev !== expected.dev || marker.ino !== expected.ino) throw new Error(`owned root marker mismatch: ${root}`);
  return true;
}

function prepareLocksStage(evidence, io = {}) {
  if (evidence.firstStop) throw new Error("route already stopped; lock preparation cannot be retried");
  if (evidence.stages["candidate-free"]?.status !== "passed") throw new Error("lock preparation is blocked before candidate-free proof");
  if (evidence.effectCounters.lockPreparation !== 0) throw new Error("lock preparation attempt was already consumed");
  if (!io.fixture) assertOwnedRoot(evidence, SCRATCH_ROOT);
  const now = new Date().toISOString();
  evidence.effectCounters.lockPreparation = 1;
  evidence.effectAttempts = evidence.effectAttempts ?? {};
  evidence.effectAttempts.lockPreparation = { attempt: 1, reservedAt: now, state: "reserved" };
  (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
  try {
    const releaseMaterials = acquireReleaseMaterials({ ...io, evidence });
    const inputs = readPinnedLockInputs();
    const semanticGraph = verifySwooshRequirement(inputs, releaseMaterials);
    const root = io.scratchRoot ?? SCRATCH_ROOT;
    const outputs = writeFiveLocks(inputs, root, { fixtureRoot: io.fixture === true });
    const ownerAfter = LOCK_PINS.map((pin) => sha256File(path.join(OWNER_ROOT, pin.file)));
    if (ownerAfter.some((digest, index) => digest !== LOCK_PINS[index].originalHash)) throw new Error("owner lock input changed during isolated preparation");
    evidence.effectAttempts.lockPreparation = { attempt: 1, reservedAt: now, completedAt: new Date().toISOString(), state: "passed" };
    evidence.lockPreparation = { baseCommit: BASE_COMMIT, baseTree: BASE_TREE, releases: releaseMaterials, semanticGraph,
      outputs, ownerLockHashes: ownerAfter };
    (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
    return evidence.lockPreparation;
  } catch (error) {
    stop(evidence, `lock preparation stopped after its one reserved attempt: ${error.message}`);
    evidence.effectAttempts.lockPreparation.state = "failed";
    evidence.effectAttempts.lockPreparation.error = error.message;
    (io.persistEvidence ?? ((value) => writeJson(EVIDENCE_FILE, value)))(evidence);
    throw error;
  }
}

function validateNodeTests(stdout) {
  const tapPlan = [...stdout.matchAll(/^1\.\.(\d+)$/gm)];
  if (stdout.startsWith("TAP version 13\n")) {
    const totals = Object.fromEntries([...stdout.matchAll(/^# (tests|pass|fail|cancelled|skipped|todo) (\d+)$/gm)]
      .map((match) => [match[1], Number(match[2])]));
    const expected = fs.readFileSync(TEST_FILE, "utf8").match(/\btest\s*\(/g)?.length ?? 0;
    const rows = [...stdout.matchAll(/^(ok|not ok) (\d+)(?:\s+-.*)?$/gm)];
    if (tapPlan.length !== 1 || Number(tapPlan[0][1]) !== expected || totals.tests !== expected || totals.pass !== expected ||
        totals.fail !== 0 || totals.cancelled !== 0 || totals.skipped !== 0 || totals.todo !== 0 || rows.length !== expected ||
        rows.some((match) => match[1] !== "ok")) {
      throw new Error("TAP test output is incomplete, failed, skipped, or has the wrong case count");
    }
    return { tests: expected, pass: expected, fail: 0, skipped: 0, reporter: "tap" };
  }
  const summary = Object.fromEntries([...stdout.matchAll(/^ℹ (tests|pass|fail|cancelled|skipped|todo) (\d+)$/gm)]
    .map((match) => [match[1], Number(match[2])]));
  const expected = fs.readFileSync(TEST_FILE, "utf8").match(/\btest\s*\(/g)?.length ?? 0;
  if (expected === 0 || summary.tests !== expected || summary.pass !== expected || summary.fail !== 0 ||
      summary.cancelled !== 0 || summary.skipped !== 0 || summary.todo !== 0) {
    throw new Error("Node test output is incomplete, failed, skipped, or has the wrong case count");
  }
  return { tests: expected, pass: expected, fail: 0, skipped: 0, reporter: "spec" };
}

function verifyCommand(name, receipt) {
  if (!COMMANDS[name]) throw new Error(`unknown candidate-free command: ${name}`);
  if (!receipt || receipt.schema !== "phase184-14-command-transcript.v1" ||
      JSON.stringify(receipt.command) !== JSON.stringify(COMMANDS[name])) {
    throw new Error(`${name} command receipt has wrong schema or argv`);
  }
  if (receipt.planSha256 !== PLAN_SHA256 || receipt.sourceBefore !== receipt.sourceAfter ||
      receipt.sourceBefore !== sha256File(__filename) || receipt.testSourceSha256 !== sha256File(TEST_FILE)) {
    throw new Error(`${name} command source or plan identity changed`);
  }
  if (receipt.cwd !== OWNER_ROOT || receipt.toolIdentity !== "functions.exec_command" || Number.isNaN(Date.parse(receipt.startedAt))) {
    throw new Error(`${name} command cwd, tool identity, or start time is invalid`);
  }
  if (!receipt.initial || typeof receipt.initial.stdoutChunk !== "string" || typeof receipt.initial.stderrChunk !== "string" ||
      receipt.initial.timedOut || receipt.initial.signal) throw new Error(`${name} initial tool result is incomplete or failed`);
  const out = [receipt.initial.stdoutChunk];
  const err = [receipt.initial.stderrChunk];
  let exitCode = receipt.initial.exitCode;
  let sessionId = receipt.initial.returnedSessionId ?? null;
  const polls = receipt.polls ?? [];
  if (Number.isInteger(exitCode)) {
    if (sessionId || polls.length) throw new Error(`${name} has a synchronous result with an unexpected session`);
  } else {
    if (!sessionId || !polls.length) throw new Error(`${name} running command lacks a tracked session`);
    for (let index = 0; index < polls.length; index++) {
      const poll = polls[index];
      if (poll.sequence !== index + 1 || poll.calledSessionId !== sessionId || poll.timedOut || poll.signal ||
          typeof poll.stdoutChunk !== "string" || typeof poll.stderrChunk !== "string") throw new Error(`${name} poll is invalid`);
      out.push(poll.stdoutChunk); err.push(poll.stderrChunk);
      if (Number.isInteger(poll.exitCode)) {
        exitCode = poll.exitCode;
        if (index !== polls.length - 1 || (poll.returnedSessionId && poll.returnedSessionId !== sessionId)) {
          throw new Error(`${name} terminal session receipt is invalid`);
        }
      } else if (poll.returnedSessionId !== sessionId) throw new Error(`${name} session identity changed`);
    }
  }
  const stdout = out.join("");
  const stderr = err.join("");
  if (exitCode !== 0 || receipt.rawOutputSha256 !== sha256(stdout) || receipt.rawErrorSha256 !== sha256(stderr)) {
    throw new Error(`${name} command exit or raw output digest is invalid`);
  }
  if (name === "tests") return { status: "passed", outputSha256: sha256(stdout), ...validateNodeTests(stdout) };
  if (name === "selftest" && stdout !== "SELFTEST PASS\n") throw new Error("selftest did not produce its exact terminal reporter");
  return { status: "passed", exitCode, outputSha256: sha256(stdout) };
}

function recordCommand(name, encoded) {
  const evidence = loadEvidence();
  verifySeal();
  if (evidence.firstStop) throw new Error("route already stopped; command receipts cannot be retried");
  if (evidence.commands[name]) throw new Error(`${name} command was already attempted`);
  const receipt = JSON.parse(Buffer.from(encoded, "base64").toString("utf8"));
  const verified = verifyCommand(name, receipt);
  evidence.commands[name] = { receipt, verified, receiptSha256: sha256(JSON.stringify(receipt)) };
  writeJson(EVIDENCE_FILE, evidence);
  verifySeal();
  return { status: "recorded", command: name, verified };
}

function verifyStage(stage) {
  if (stage === "terminal") return verifyTerminal();
  const evidence = loadEvidence();
  verifySeal();
  const expected = {
    "candidate-free": ["syntax", "tests", "selftest"],
    preallocation: [], local: [], hosted: [],
  };
  if (!(stage in expected)) throw new Error(`unknown stage: ${stage}`);
  if (evidence.firstStop) throw new Error(`stage ${stage} blocked by first stop: ${evidence.firstStop.reason}`);
  if (stage === "candidate-free") {
    for (const name of expected[stage]) {
      if (!evidence.commands[name]) throw new Error(`candidate-free blocked; missing ${name} receipt`);
      verifyCommand(name, evidence.commands[name].receipt);
    }
    evidence.stages[stage] = { status: "passed", checkedAt: new Date().toISOString(), commandNames: expected[stage] };
    writeJson(EVIDENCE_FILE, evidence);
    return { status: "passed", stage };
  }
  gateStage(evidence, stage);
  const receipt = evidence.stages[stage];
  if (receipt?.status !== "passed") throw new Error(`stage ${stage} has no passing receipt`);
  return { status: "passed", stage, receiptSha256: sha256(JSON.stringify(receipt)) };
}

function finalize(evidence = fs.existsSync(EVIDENCE_FILE) ? loadEvidence() : newEvidence(), io = {}) {
  const snapshotOwner = io.ownerSnapshot ?? ownerSnapshot;
  const snapshotReports = io.protectedReportPreimages ?? protectedReportPreimages;
  const persist = io.writeJson ?? writeJson;
  const evidenceFile = io.evidenceFile ?? EVIDENCE_FILE;
  const terminalFile = io.terminalFile ?? TERMINAL_FILE;
  if (evidence.mode === "pre-initialization-blocked" && evidence.ownerPreimage) {
    evidence.ownerPreimageRefresh = { previousSha256: sha256(JSON.stringify(evidence.ownerPreimage)),
      reason: "captured again before finalization after narrowing exclusions to exact route-owned source and generated paths" };
    evidence.ownerPreimage = snapshotOwner();
  }
  if (!evidence.firstStop) {
    const readiness = (io.checkReadiness ?? checkReadiness)();
    stop(evidence, !evidence.sourceSealSha256
      ? `pre-initialization readiness blocked: ${readiness.problems.join("; ")}`
      : "route finalized before all approved evidence stages were completed");
  }
  if (!evidence.ownerPreimage) evidence.ownerPreimage = snapshotOwner();
  if (!evidence.reportPreimages) evidence.reportPreimages = snapshotReports();
  const ownerAfter = snapshotOwner();
  const reportAfter = snapshotReports();
  evidence.taskOwnedSourceRefreshes ??= [];
  const reportMatches = JSON.stringify(evidence.reportPreimages ?? {}) === JSON.stringify(reportAfter);
  const ownerSnapshotMatches = !!evidence.ownerPreimage && JSON.stringify(evidence.ownerPreimage) === JSON.stringify(ownerAfter);
  const ownerHeadMatches = ownerSnapshotMatches && evidence.ownerPreimage.head === ownerAfter.head;
  const ownerIndexMatches = ownerSnapshotMatches && evidence.ownerPreimage.indexSha256 === ownerAfter.indexSha256;
  const ownerPorcelainMatches = ownerSnapshotMatches && evidence.ownerPreimage.porcelainSha256 === ownerAfter.porcelainSha256;
  const routeRoots = [ROUTE_ROOT, PREFLIGHT_ROOT, SCRATCH_ROOT].map((root) => ({ path: root, exists: fs.existsSync(root) }));
  const prior = fs.existsSync(PRIOR_CUSTODY_FILE) ? JSON.parse(fs.readFileSync(PRIOR_CUSTODY_FILE, "utf8")) : null;
  evidence.terminal = {
    schema: "phase184-14-terminal.v1", checkedAt: new Date().toISOString(), disposition: "blocked",
    firstStop: evidence.firstStop, effectCounters: evidence.effectCounters, ownerHeadMatches, ownerIndexMatches, ownerPorcelainMatches,
    ownerSnapshotMatches, ownerSnapshotSha256: sha256(JSON.stringify(evidence.ownerPreimage ?? null)),
    ownerAfterSnapshotSha256: sha256(JSON.stringify(ownerAfter)), ownerAfter,
    reportPreimagesMatch: reportMatches,
    reportPreimagesSha256: sha256(JSON.stringify(evidence.reportPreimages ?? null)),
    reportAfterSha256: sha256(JSON.stringify(reportAfter)),
    sourceHashes: sourceSnapshotSafe(), planSha256: fs.existsSync(PLAN_FILE) ? sha256File(PLAN_FILE) : null,
    taskOwnedSourceRefreshes: evidence.taskOwnedSourceRefreshes ?? [],
    ownerPreimageRefresh: evidence.ownerPreimageRefresh ?? null,
    preInitialization: !evidence.sourceSealSha256,
    routeRoots,
    priorCustody: prior ? { path: path.relative(OWNER_ROOT, PRIOR_CUSTODY_FILE), sha256: sha256File(PRIOR_CUSTODY_FILE),
      status: prior.status, historicalImageRows: prior.docker?.baselineImageRows ?? null,
      reportedHistoricalCurrentRows: prior.docker?.currentRowsPresent ?? false,
      currentImageRows: prior.docker?.currentInventory?.images?.length ?? null,
      diskAttribution: prior.docker?.diskObservation?.attribution ?? "unavailable", retainedRoots: prior.roots ?? [] } : null,
  };
  if (!io.writeJson && !fs.existsSync(RETAINED_DIR)) fs.mkdirSync(RETAINED_DIR, { recursive: true, mode: 0o700 });
  persist(evidenceFile, evidence);
  persist(terminalFile, evidence.terminal);
  return evidence.terminal;
}

function verifyTerminal() {
  const evidence = loadEvidence();
  if (evidence.sourceSealSha256) verifySeal();
  if (!evidence.terminal) throw new Error("terminal readback has not been recorded");
  const terminal = evidence.terminal;
  if (terminal.schema !== "phase184-14-terminal.v1" || !terminal.firstStop || terminal.disposition !== "blocked") {
    throw new Error("terminal disposition is missing or unsupported");
  }
  if (JSON.stringify(terminal.effectCounters) !== JSON.stringify(evidence.effectCounters) ||
      Object.values(evidence.effectCounters).some((count) => count !== 0)) throw new Error("terminal effect counters are nonzero or mismatched");
  const ownerAfter = ownerSnapshot();
  const reportAfter = protectedReportPreimages();
  if (!terminal.preInitialization || evidence.sourceSealSha256 || !terminal.ownerSnapshotMatches || !terminal.ownerHeadMatches ||
      !terminal.ownerIndexMatches || !terminal.ownerPorcelainMatches || !terminal.reportPreimagesMatch ||
      JSON.stringify(terminal.taskOwnedSourceRefreshes ?? []) !== JSON.stringify(evidence.taskOwnedSourceRefreshes ?? []) ||
      JSON.stringify(evidence.ownerPreimage) !== JSON.stringify(ownerAfter) ||
      JSON.stringify(evidence.reportPreimages) !== JSON.stringify(reportAfter) ||
      terminal.ownerSnapshotSha256 !== sha256(JSON.stringify(evidence.ownerPreimage)) ||
      terminal.ownerAfterSnapshotSha256 !== sha256(JSON.stringify(ownerAfter)) ||
      terminal.reportPreimagesSha256 !== sha256(JSON.stringify(evidence.reportPreimages)) ||
      terminal.reportAfterSha256 !== sha256(JSON.stringify(reportAfter))) throw new Error("terminal owner/index/porcelain/path or report preimages changed");
  if (terminal.planSha256 !== PLAN_SHA256 || !terminal.sourceHashes ||
      JSON.stringify(Object.entries(terminal.sourceHashes).sort()) !== JSON.stringify(Object.entries(sourceSnapshotSafe()).sort())) {
    throw new Error("terminal source snapshot changed after readback");
  }
  const expectedRouteRoots = [ROUTE_ROOT, PREFLIGHT_ROOT, SCRATCH_ROOT];
  if (!Array.isArray(terminal.routeRoots) || terminal.routeRoots.length !== 3 ||
      JSON.stringify(terminal.routeRoots.map((row) => row.path)) !== JSON.stringify(expectedRouteRoots) ||
      terminal.routeRoots.some((row) => row.exists || fs.existsSync(row.path)) ||
      [ROUTE_ROOT, PREFLIGHT_ROOT, SCRATCH_ROOT].some((root) => fs.existsSync(root))) {
    throw new Error("pre-initialization terminal requires all fresh route roots to remain absent");
  }
  const prior = JSON.parse(fs.readFileSync(PRIOR_CUSTODY_FILE, "utf8"));
  if (prior.status !== "blocked" || terminal.priorCustody?.status !== "blocked" ||
      terminal.priorCustody.sha256 !== sha256File(PRIOR_CUSTODY_FILE) ||
      terminal.priorCustody.currentImageRows !== prior.docker?.currentInventory?.images?.length ||
      terminal.priorCustody.reportedHistoricalCurrentRows !== false ||
      terminal.priorCustody.historicalImageRows !== 237 ||
      terminal.priorCustody.diskAttribution !== "unattributed" ||
      !Array.isArray(prior.roots) || prior.roots.length !== 3 || prior.roots.some((row) => !row.retained)) {
    throw new Error("terminal prior-custody record does not preserve the verified Docker stop and old roots");
  }
  for (const row of prior.roots) {
    const current = inspectRetainedPriorRoot({ path: row.path, nonceMatch: true, deviceMatch: true, inodeMatch: true }, row.names);
    if (current.dev !== row.dev || current.ino !== row.ino || current.nonce !== row.nonce || current.markerSha256 !== row.markerSha256) {
      throw new Error(`retained prior root identity changed: ${row.path}`);
    }
  }
  const terminalFile = JSON.parse(fs.readFileSync(TERMINAL_FILE, "utf8"));
  if (JSON.stringify(terminalFile) !== JSON.stringify(terminal)) throw new Error("terminal readback file differs from evidence terminal object");
  return { status: "passed", disposition: "blocked-before-initialization", reason: terminal.firstStop.reason,
    effectCounters: terminal.effectCounters, historicalImageRows: terminal.priorCustody.historicalImageRows,
    currentImageRows: terminal.priorCustody.currentImageRows, retainedRoots: prior.roots.length };
}

function dispatch(command, args = [], io = {}) {
  const handler = ROUTE_HANDLERS[command];
  if (!handler) throw new Error(`unknown command: ${command}`);
  return handler(args, io);
}

function main(argv = process.argv.slice(2), io = {}) {
  const [command, ...args] = argv;
  if (!command || !ROUTE_HANDLERS[command]) throw new Error(`usage: ${path.basename(__filename)} ${Object.keys(ROUTE_HANDLERS).join("|")}`);
  return dispatch(command, args, io);
}

if (require.main === module) {
  try {
    const result = main();
    if (process.argv[2] === "selftest") process.stdout.write("SELFTEST PASS\n");
    else process.stdout.write(`${JSON.stringify(result, null, 2)}\n`);
    if (process.argv[2] === "check-readiness" && !result.ready) process.exitCode = 1;
  } catch (error) {
    process.stderr.write(`${error.message}\n`);
    process.exitCode = 1;
  }
}

module.exports = { parseToolchainIdentity, parseMixLock, transformLock, verifyFiveLockSet, readPinnedLockInputs, writeFiveLocks,
  lockRegistryRows, validateRegistryReceipt, validateCacheCopyProof,
  hexRequirementEquivalent, verifySwooshRequirement, validateReleaseMetadata, validateArchiveDigestProof,
  inspectOfficialArchive, readTarMembers, releaseFixtureProofs, verifyPriorDockerReceipts, inspectRetainedPriorRoot, validateNoOpenConsumer,
  validateNodeTests, verifyCommand, gateStage, selftest, main, checkReadiness, ownerPorcelainDigestFromOutput, sha256 };
