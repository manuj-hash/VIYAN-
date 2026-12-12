import test from "node:test";
import assert from "node:assert/strict";
import { parseFeedEntries } from "./feed-adapter.mjs";

test("parses RSS items with title, link, description and publication date", () => {
  const xml = \`<?xml version="1.0"?><rss><channel><item><title>Student Scholarship Scheme</title><link>https://example.gov.in/scholarship</link><description><![CDATA[Financial assistance for students]]></description><pubDate>Fri, 11 Dec 2026 10:00:00 GMT</pubDate><guid>scholarship-1</guid></item></channel></rss>\`;
  const items = parseFeedEntries(xml, "application/rss+xml");
  assert.equal(items.length, 1);
  assert.equal(items[0].title, "Student Scholarship Scheme");
  assert.equal(items[0].link, "https://example.gov.in/scholarship");
  assert.match(items[0].summary, /Financial assistance/);
  assert.equal(items[0].id, "scholarship-1");
});

test("parses Atom alternate links and dates", () => {
  const xml = \`<feed xmlns="http://www.w3.org/2005/Atom"><entry><title>Farmer support programme</title><link rel="alternate" href="https://example.gov.in/farmer"/><id>tag:example.gov.in,2026:1</id><updated>2026-12-12T08:00:00Z</updated><summary>Support for eligible farmers</summary></entry></feed>\`;
  const items = parseFeedEntries(xml, "application/atom+xml");
  assert.equal(items.length, 1);
  assert.equal(items[0].link, "https://example.gov.in/farmer");
  assert.equal(items[0].published, "2026-12-12T08:00:00Z");
});

test("parses JSON Feed entries", () => {
  const feed = JSON.stringify({ version: "https://jsonfeed.org/version/1.1", items: [{ id: "1", url: "https://example.gov.in/service", title: "Free certificate camp", content_text: "Apply for a certificate without a fee." }] });
  const items = parseFeedEntries(feed, "application/feed+json");
  assert.equal(items.length, 1);
  assert.equal(items[0].link, "https://example.gov.in/service");
});

test("ignores malformed and empty feeds safely", () => {
  assert.deepEqual(parseFeedEntries("<rss><channel></channel></rss>", "application/rss+xml"), []);
  assert.deepEqual(parseFeedEntries("{broken", "application/feed+json"), []);
});
