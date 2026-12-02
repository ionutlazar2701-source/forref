import { readFileSync, writeFileSync } from "node:fs";
import http from "node:http";
import { activateSelectedMatch } from "../utils/selected_activation.js";
import { commitVerified } from "../utils/match_registry.js";
import { createSelectedTransport } from "../utils/selected_transport.js";

function textStore(path) {
  return {
    read() {
      try {
        const text = readFileSync(path, "utf8");
        if (!text) return { status: "absent" };
        return { status: "ok", text: text };
      } catch (err) {
        if (err && err.code === "ENOENT") return { status: "absent" };
        return { status: "unreadable" };
      }
    },
    write(text) {
      writeFileSync(path, text);
      const back = this.read();
      if (!back || back.status !== "ok" || back.text !== text) return { status: "unverified" };
      return { status: "ok", text: text };
    },
  };
}

function provisionStore(rootPath, admissionPath) {
  function readPath(path) {
    try {
      const text = readFileSync(path, "utf8");
      if (text == null || text === "") return { status: "absent" };
      return { status: "ok", text: text };
    } catch (err) {
      if (err && err.code === "ENOENT") return { status: "absent" };
      return { status: "unverified" };
    }
  }
  function writePath(path, text) {
    try {
      writeFileSync(path, text);
    } catch (err) {
      return { status: "unverified" };
    }
    const back = readPath(path);
    if (back.status !== "ok" || back.text !== text) return { status: "unverified" };
    return { status: "ok", text: text };
  }
  return {
    readRoot() {
      return readPath(rootPath);
    },
    readAdmission() {
      return readPath(admissionPath);
    },
    writeRoot(text) {
      return writePath(rootPath, text);
    },
    writeAdmission(text) {
      return writePath(admissionPath, text);
    },
  };
}

function postJson(url, body) {
  const payload = JSON.stringify(body);
  const target = new URL(url);
  return new Promise((resolve, reject) => {
    const request = http.request({
      hostname: target.hostname,
      port: target.port,
      path: target.pathname,
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Content-Length": Buffer.byteLength(payload),
      },
    }, (response) => {
      const chunks = [];
      response.on("data", (chunk) => chunks.push(chunk));
      response.on("end", () => {
        try {
          resolve(JSON.parse(Buffer.concat(chunks).toString("utf8")));
        } catch (err) {
          reject(err);
        }
      });
    });
    request.on("error", reject);
    request.write(payload);
    request.end();
  });
}

async function main() {
  const dir = process.env.FORREF_WATCH_DIR;
  const manifest = JSON.parse(readFileSync(process.env.FORREF_ACTIVATION_MANIFEST, "utf8"));
  const registry = textStore(dir + "/forref_watch_match_registry_v1.txt");
  if (registry.read().status === "absent") {
    for (const match of manifest.matches) {
      const saved = commitVerified(registry, {
        matchId: match.matchId,
        homeTeamId: match.homeTeamId,
        homeName: match.homeName,
        awayTeamId: match.awayTeamId,
        awayName: match.awayName,
        halfDurationMs: match.halfDurationMs,
        contentHash: match.contentHash,
        writerDeviceId: match.writerDeviceId,
        requestId: match.requestId,
        generation: 1,
        status: "verified",
      });
      if (!saved.ok) throw new Error(saved.reason || "registry");
    }
  }
  const offline = process.env.FORREF_ACTIVATION_OFFLINE === "1";
  const result = await activateSelectedMatch({
    controlled: true,
    matchId: manifest.select,
    latestMatchId: manifest.latest,
    registry: registry,
    installation: textStore(dir + "/installation.txt"),
    transportEnabled: !offline,
    openProvision(rootName, admissionName) {
      return provisionStore(dir + "/" + rootName, dir + "/" + admissionName);
    },
    request: createSelectedTransport({
      controlled: true,
      post: (body) => postJson(manifest.bridge, body),
    }),
  });
  process.stdout.write(JSON.stringify(result) + "\n");
}

main().catch((err) => {
  process.stderr.write(String(err && err.stack ? err.stack : err) + "\n");
  process.exit(1);
});
