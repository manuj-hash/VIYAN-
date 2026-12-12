// Conservative availability classification. Missing dates never imply permanence.
const permanentSignals = [
  /\b(permanent|ongoing|continuous(?:ly)? available|throughout the year|year[- ]round|open[- ]ended|apply any time|no closing date|no last date)\b/i,
  /நிரந்தரமாக|தொடர்ந்து வழங்கப்படும்|ஆண்டு முழுவதும்|எப்போதும் விண்ணப்பிக்கலாம்/
];
const recurringSignals = [
  /\b(annual(?:ly)?|every year|each year|yearly|once a year|per academic year|seasonal|periodic(?:ally)?)\b/i,
  /ஆண்டுதோறும்|ஒவ்வொரு ஆண்டும்|வருடந்தோறும்|கல்வியாண்டு தோறும்/
];
const limitedSignals = [
  /\b(last date|deadline|applications close|apply before|from .* to |limited period|one[- ]time camp)\b/i,
  /கடைசி தேதி|விண்ணப்பிக்க இறுதி நாள்|குறிப்பிட்ட காலம்/
];

export function classifyAvailability(text, dates = {}) {
  const value = String(text || "");
  const hasClosingDate = Boolean(dates.validUntil || dates.applicationClosesAt);
  if (permanentSignals.some(re => re.test(value))) {
    return { availability_model: "permanent", availability_status: "ongoing", application_mode: "continuous", basis: "explicit_continuity_language", review_required: true };
  }
  if (recurringSignals.some(re => re.test(value))) {
    return { availability_model: "recurring", availability_status: "unknown", application_mode: "periodic", basis: "explicit_recurrence_language", review_required: true };
  }
  if (hasClosingDate || limitedSignals.some(re => re.test(value))) {
    return { availability_model: "limited_period", availability_status: "unknown", application_mode: "seasonal", basis: hasClosingDate ? "source_closing_date" : "explicit_limited_period_language", review_required: true };
  }
  return { availability_model: "unknown", availability_status: "unknown", application_mode: "unknown", basis: "insufficient_source_evidence", review_required: true };
}
