// Strict read-back for bounded exchange files. No descriptor or append API.
// Only absence reported by both observations is eligible for a first write.
const encoding = { encoding: "utf8" };

function missing(error) {
  return error?.code ? error.code === "ENOENT" : /^ENOENT(?::|$)/.test(error?.message || "");
}

export function readExchangeFile(fs, path, limit) {
  try {
    let stat;
    try { stat = fs.statSync({ path }); }
    catch (error) { if (!missing(error)) throw error; }
    // Don't read an oversized or unknown existing file.
    if (stat !== undefined &&
        (!stat || !Number.isSafeInteger(stat.size) || stat.size < 1 || stat.size > limit)) {
      return { status: "uncertain" };
    }
    let text;
    try { text = fs.readFileSync({ path, options: encoding }); }
    catch (error) { if (!missing(error)) throw error; }
    if (stat === undefined && text === undefined) return { status: "absent" };
    if (stat && typeof text === "string" && text.length === stat.size && !/[^\x00-\x7f]/.test(text)) {
      return { status: "read", text };
    }
  } catch {
    // Neither an IO error nor an unexpected native return is absence.
  }
  return { status: "uncertain" };
}

export function writeExchangeFile(fs, path, text, limit) {
  if (!text || text.length > limit || /[^\x00-\x7f]/.test(text)) return false;
  try { fs.writeFileSync({ path, data: text, options: encoding }); }
  catch { return false; }
  return readExchangeFile(fs, path, limit).text === text;
}
