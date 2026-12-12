const blockedExtensions = /\.(?:pdf|png|jpe?g|gif|svg|webp|ico|css|js|mjs|map|woff2?|ttf|eot|zip|rar|7z|mp[34]|avi|mov|xlsx?|docx?|pptx?)$/i;
const ignoredSchemes = /^(?:mailto:|tel:|javascript:|data:|blob:|#)/i;
const normalizeText = value => String(value || "").replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim().slice(0, 500);

export function extractSameOriginLinks(html, pageUrl, { maxLinks = 200 } = {}) {
  const base = new URL(pageUrl);
  const output = new Map();
  const anchors = String(html || "").matchAll(/<a\b([^>]*)>([\s\S]*?)<\/a\s*>/gi);
  for (const match of anchors) {
    const href = match[1].match(/\bhref\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i);
    if (!href) continue;
    const raw = (href[1] ?? href[2] ?? href[3] ?? "").trim();
    if (!raw || ignoredSchemes.test(raw)) continue;
    let target;
    try { target = new URL(raw, base); } catch { continue; }
    if (!["http:", "https:"].includes(target.protocol)) continue;
    if (target.origin !== base.origin) continue;
    if (target.username || target.password) continue;
    if (blockedExtensions.test(target.pathname)) continue;
    target.hash = "";
    const canonical = target.href;
    if (canonical === base.href || output.has(canonical)) continue;
    output.set(canonical, {
      discovered_url: raw,
      canonical_url: canonical,
      link_text: normalizeText(match[2])
    });
    if (output.size >= maxLinks) break;
  }
  return [...output.values()];
}
