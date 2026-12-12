import test from "node:test";
import assert from "node:assert/strict";
import { discoverDirectoryTree } from "./directory-discovery.mjs";

test("discovers links across bounded directory levels", async () => {
  const pages = {
    "https://dept.gov.in/": '<a href="/schemes">Schemes</a>',
    "https://dept.gov.in/schemes": '<a href="/schemes/student">Student schemes</a>',
    "https://dept.gov.in/schemes/student": '<a href="/apply">Apply</a>'
  };
  const result = await discoverDirectoryTree({
    roots:["https://dept.gov.in/"],
    allowedHosts:["dept.gov.in"],
    maxDepth:2,
    fetchPage:async url=>({status:200,contentType:"text/html",html:pages[url] || ""})
  });
  assert.equal(result.pages_scanned,3);
  assert.deepEqual(result.candidates.map(x=>x.canonical_url),[
    "https://dept.gov.in/schemes",
    "https://dept.gov.in/schemes/student",
    "https://dept.gov.in/apply"
  ]);
});

test("does not fetch pages beyond maximum depth", async () => {
  const visited=[];
  const result=await discoverDirectoryTree({
    roots:["https://dept.gov.in/"],
    maxDepth:0,
    fetchPage:async url=>{visited.push(url);return {status:200,contentType:"text/html",html:'<a href="/child">Child</a>'};}
  });
  assert.deepEqual(visited,["https://dept.gov.in/"]);
  assert.equal(result.candidates.length,1);
});

test("honours page cap and reports unprocessed queue", async () => {
  const result=await discoverDirectoryTree({
    roots:["https://dept.gov.in/"],
    maxPages:1,
    maxDepth:2,
    fetchPage:async()=>({status:200,contentType:"text/html",html:'<a href="/a">A</a><a href="/b">B</a>'})
  });
  assert.equal(result.pages_scanned,1);
  assert.equal(result.truncated,true);
  assert.equal(result.remaining_queue,0);
});

test("does not follow off-allowlist hosts or redirect outside allowlist", async () => {
  let calls=0;
  const result=await discoverDirectoryTree({
    roots:["https://dept.gov.in/"],
    allowedHosts:["dept.gov.in"],
    fetchPage:async()=>{calls++;return {status:200,contentType:"text/html",finalUrl:"https://other.example/",html:'<a href="/x">X</a>'};}
  });
  assert.equal(calls,1);
  assert.equal(result.pages_scanned,0);
  assert.equal(result.candidates.length,0);
});

test("excludes login and account paths", async () => {
  const result=await discoverDirectoryTree({
    roots:["https://dept.gov.in/"],
    fetchPage:async()=>({status:200,contentType:"text/html",html:'<a href="/login">Login</a><a href="/services">Services</a>'})
  });
  assert.deepEqual(result.candidates.map(x=>x.canonical_url),["https://dept.gov.in/services"]);
});

test("records page failures and continues with remaining roots", async () => {
  const result=await discoverDirectoryTree({
    roots:["https://a.gov.in/","https://b.gov.in/"],
    allowedHosts:["a.gov.in","b.gov.in"],
    fetchPage:async url=>{if(url.includes("a.gov.in"))throw new Error("temporary error");return {status:200,contentType:"text/html",html:""};}
  });
  assert.equal(result.pages_scanned,1);
  assert.equal(result.failures.length,1);
});
