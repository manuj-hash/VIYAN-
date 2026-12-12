const decodeEntities = value => String(value || "")
  .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
  .replace(/&quot;/g, '"').replace(/&apos;|&#39;/g, "'")
  .replace(/&#(\\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
  .replace(/&#x([\\da-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)));

const stripMarkup = value => decodeEntities(String(value || "")
  .replace(/<!\\[CDATA\\[([\\s\\S]*?)\\]\\]>/g, "$1")
  .replace(/<script\\b[^>]*>[\\s\\S]*?<\\/script>/gi, " ")
  .replace(/<style\\b[^>]*>[\\s\\S]*?<\\/style>/gi, " ")
  .replace(/<[^>]+>/g, " "))
  .replace(/\\s+/g, " ").trim();

function tagValue(xml, name) {
  const match = xml.match(new RegExp("<(?:[\\w.-]+:)?" + name + "\\b[^>]*>([\\s\\S]*?)<\\/(?:[\\w.-]+:)?" + name + "\\s*>", "i"));
  return match ? stripMarkup(match[1]) : "";
}

function atomLink(entry) {
  const links = [...entry.matchAll(/<(?:[\\w.-]+:)?link\\b([^>]*)\\/?\s*>/gi)];
  for (const match of links) {
    const attrs = match[1];
    const href = attrs.match(/\\bhref\\s*=\\s*["']([^"']+)["']/i)?.[1];
    const rel = attrs.match(/\\brel\\s*=\\s*["']([^"']+)["']/i)?.[1] || "alternate";
    if (href && rel === "alternate") return decodeEntities(href);
  }
  return links.length ? decodeEntities(links[0][1].match(/\\bhref\\s*=\\s*["']([^"']+)["']/i)?.[1] || "") : "";
}

export function parseFeedEntries(raw, mime = "") {
  const source = String(raw || "");
  if (/json/i.test(mime) || /^\\s*\\{/.test(source)) {
    let feed;
    try { feed = JSON.parse(source); } catch { return []; }
    if (!Array.isArray(feed.items)) return [];
    return feed.items.map(item => ({
      id: String(item.id || item.url || item.external_url || ""),
      title: stripMarkup(item.title || ""),
      link: String(item.url || item.external_url || ""),
      summary: stripMarkup(item.summary || item.content_text || item.content_html || ""),
      published: item.date_published || item.date_modified || null
    })).filter(item => item.title && (item.link || item.id));
  }

  const blocks = [...source.matchAll(/<(item|entry)\\b[^>]*>([\\s\\S]*?)<\\/\\1\\s*>/gi)];
  return blocks.map((match, index) => {
    const block = match[2];
    const atom = match[1].toLowerCase() === "entry";
    const title = tagValue(block, "title");
    const link = atom ? atomLink(block) : tagValue(block, "link");
    const summary = tagValue(block, atom ? "summary" : "description") ||
      tagValue(block, "encoded") || tagValue(block, "content");
    const id = tagValue(block, atom ? "id" : "guid") || link || String(index);
    const published = tagValue(block, atom ? "published" : "pubDate") ||
      tagValue(block, "updated");
    return { id, title, link: decodeEntities(link), summary, published: published || null };
  }).filter(item => item.title && (item.link || item.id));
}
