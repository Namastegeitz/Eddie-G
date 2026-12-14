import { describe, expect, it } from "vitest";
import { claimsRegister, isUsable, lintText } from "@clc/content";

describe("What the science says cards", () => {
  it("show only graded claims, and their shown text passes the never-say rules", () => {
    const shown = claimsRegister.claims.filter(isUsable);
    expect(shown.length).toBeGreaterThan(15);
    expect(shown.some((c) => c.id === "C-MIND-01")).toBe(false); // still waiting for a grade
    for (const c of shown) {
      expect(lintText(`${c.plainSummary} ${c.whatWeSay}`), c.id).toEqual([]);
    }
  });
});
