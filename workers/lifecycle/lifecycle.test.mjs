import test from "node:test";
import assert from "node:assert/strict";

const cycleStatuses = new Set(["announced","upcoming","open","deadline_passed","closed","paused","form_not_released"]);
function cycleStatus(cycle, now) {
  if (!["announced","upcoming","open"].includes(cycle.status)) return cycle.status;
  const opens = cycle.opensAt ? Date.parse(cycle.opensAt) : null;
  const closes = cycle.closesAt ? Date.parse(cycle.closesAt) : null;
  if (opens !== null && opens > now) return "upcoming";
  if (closes !== null && closes < now) return "deadline_passed";
  if ((opens !== null || closes !== null) &&
      (opens === null || opens <= now) && (closes === null || closes >= now)) return "open";
  return cycle.status;
}
function opportunityStatus(opportunity, latestCycle, nowDate) {
  if (opportunity.availabilityStatus === "discontinued") return "discontinued";
  if (opportunity.availabilityStatus === "temporarily_paused") return "paused";
  if (opportunity.availabilityStatus === "ended") return "closed";
  if (opportunity.availabilityModel === "permanent" && opportunity.availabilityStatus === "ongoing") return "open";
  if (opportunity.availabilityModel === "limited_period" && opportunity.validUntil && opportunity.validUntil < nowDate) return "closed";
  if (["recurring","limited_period","one_time"].includes(opportunity.availabilityModel)) {
    const map = {open:"open",upcoming:"upcoming",announced:"upcoming",form_not_released:"form_not_released",paused:"paused",deadline_passed:"deadline_passed",closed:"closed"};
    return map[latestCycle?.status] ?? (opportunity.availabilityModel === "recurring" ? "upcoming" : opportunity.currentStatus);
  }
  return opportunity.currentStatus;
}

const NOW = Date.parse("2026-12-12T12:00:00Z");
const DATE = "2026-12-12";

test("permanent ongoing services remain open even without a cycle or closing date", () => {
  assert.equal(opportunityStatus({availabilityModel:"permanent",availabilityStatus:"ongoing",currentStatus:"closed"},null,DATE),"open");
});
test("temporary pause and official discontinuation override availability model", () => {
  assert.equal(opportunityStatus({availabilityModel:"permanent",availabilityStatus:"temporarily_paused"},null,DATE),"paused");
  assert.equal(opportunityStatus({availabilityModel:"permanent",availabilityStatus:"discontinued"},null,DATE),"discontinued");
});
test("recurring opportunity reopens when a new cycle is open", () => {
  assert.equal(opportunityStatus({availabilityModel:"recurring",availabilityStatus:"unknown"}, {status:"open"},DATE),"open");
});
test("recurring opportunity without a current cycle remains upcoming, not permanently expired", () => {
  assert.equal(opportunityStatus({availabilityModel:"recurring",availabilityStatus:"unknown"},null,DATE),"upcoming");
});
test("past application close date advances a cycle without deleting it", () => {
  assert.equal(cycleStatus({status:"open",opensAt:"2026-11-01T00:00:00Z",closesAt:"2026-12-01T00:00:00Z"},NOW),"deadline_passed");
});
test("future application cycle is upcoming", () => {
  assert.equal(cycleStatus({status:"announced",opensAt:"2027-01-01T00:00:00Z",closesAt:"2027-02-01T00:00:00Z"},NOW),"upcoming");
});
test("unknown availability is not guessed from missing dates", () => {
  assert.equal(opportunityStatus({availabilityModel:"unknown",availabilityStatus:"unknown",currentStatus:"open"},null,DATE),"open");
});
test("manual paused, closed and form-not-released cycle decisions are preserved", () => {
  for (const status of ["paused","closed","form_not_released","deadline_passed"]) {
    assert.equal(cycleStatus({status,opensAt:"2026-01-01T00:00:00Z",closesAt:"2026-12-01T00:00:00Z"},NOW),status);
  }
});
