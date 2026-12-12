import test from "node:test";
import assert from "node:assert/strict";
import { extractSameOriginLinks } from "./link-discovery.mjs";

test("extracts same-origin links and resolves relative paths", () => {
  const links = extractSameOriginLinks(
    '<a href="/schemes">Schemes</a><a href="services/list">Public services</a>',
    "https://dept.gov.in/"
  );
  assert.equal(links.length, 2);
  assert.equal(links[0].canonical_url, "https://dept.gov.in/schemes");
  assert.equal(links[1].canonical_url, "https://dept.gov.in/services/list");
});

test("rejects external hosts, scripts, mailto and file assets", () => {
  const links = extractSameOriginLinks(
    '<a href="https://evil.example/steal">external</a><a href="javascript:alert(1)">bad</a><a href="mailto:x@y.in">mail</a><a href="/file.pdf">pdf</a>',
    "https://dept.gov.in/"
  );
  assert.deepEqual(links, []);
});

test("deduplicates URLs, removes fragments and preserves useful link text", () => {
  const links = extractSameOriginLinks(
    '<a href="/apply#form">Apply now</a><a href="/apply">Application form</a>',
    "https://dept.gov.in/"
  );
  assert.equal(links.length, 1);
  assert.equal(links[0].canonical_url, "https://dept.gov.in/apply");
  assert.equal(links[0].link_text, "Apply now");
});

test("caps the number of links", () => {
  const html = Array.from({length: 5}, (_, i) => '<a href="/p' + i + '">Page ' + i + '</a>').join("");
  assert.equal(extractSameOriginLinks(html, "https://dept.gov.in/", {maxLinks: 2}).length, 2);
});
