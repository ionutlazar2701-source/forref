const stub = new URL("./zos_bundle.js", import.meta.url).href;

export async function resolve(specifier, context, nextResolve) {
  if (specifier.startsWith("@zos/") || specifier.startsWith("@zeppos/")) {
    return { shortCircuit: true, url: stub };
  }
  if ((specifier.startsWith("./") || specifier.startsWith("../")) && !specifier.endsWith(".js") && !specifier.endsWith(".json")) {
    return nextResolve(specifier + ".js", context);
  }
  return nextResolve(specifier, context);
}

export async function load(url, context, nextLoad) {
  const loaded = await nextLoad(url, context);
  if (!url.includes("/page/gt/")) return loaded;
  const source = typeof loaded.source === "string" ? loaded.source : Buffer.from(loaded.source).toString("utf8");
  return {
    format: "module",
    source: "const Page = globalThis.Page;\n" + source,
    shortCircuit: true,
  };
}
