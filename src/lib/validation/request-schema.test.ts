import { describe, expect, it } from "vitest";
import {
  cleanBlock,
  cleanLine,
  hasAtMostTwoDecimals,
  LIMITS,
  localToday,
  requestSchema,
  stripControlChars,
} from "./request-schema";

// Format a Date as YYYY-MM-DD in local time, matching how the schema
// interprets needed-by dates (local midnight).
const toLocalIsoDate = (date: Date) => {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const day = String(date.getDate()).padStart(2, "0");
  return `${year}-${month}-${day}`;
};

const daysFromToday = (days: number) => {
  const date = localToday();
  date.setDate(date.getDate() + days);
  return toLocalIsoDate(date);
};

describe("F2: Input Validation (F2.1, F2.2, F2.3)", () => {
  const validFutureDate = daysFromToday(30);
  const todayDate = daysFromToday(0);
  const yesterdayDate = daysFromToday(-1);

  const baseRequest = {
    requesterEmail: "faculty@howard.edu",
    department: "Physics",
    fundingSource: "department",
    amount: 500,
    neededBy: validFutureDate,
    priority: "medium",
    description: "Spectrometer calibration.",
  };

  const fieldErrorsFor = (input: Record<string, unknown>) => {
    const parsed = requestSchema.safeParse(input);
    expect(parsed.success).toBe(false);
    if (parsed.success) throw new Error("Expected validation to fail.");
    return parsed.error.flatten().fieldErrors;
  };

  describe("F2.1 & F2.3.1: Valid request inputs across funding sources", () => {
    it("accepts a valid department-funded request and normalizes email and whitespace (F2.3.1)", () => {
      const parsed = requestSchema.safeParse({
        requesterEmail: "  Faculty.Member@Howard.edu ",
        department: "  Computer   Science ",
        fundingSource: "department",
        amount: "1450.75",
        neededBy: validFutureDate,
        priority: "medium",
        description: "  Lab GPU workstation replacement.\r\nIncludes warranty.  ",
      });

      expect(parsed.success).toBe(true);
      if (parsed.success) {
        expect(parsed.data.requesterEmail).toBe("faculty.member@howard.edu");
        expect(parsed.data.department).toBe("Computer Science");
        expect(parsed.data.amount).toBe(1450.75);
        expect(parsed.data.description).toBe(
          "Lab GPU workstation replacement.\nIncludes warranty.",
        );
      }
    });

    it("accepts a valid research-funded request and normalizes PI prefix (F2.3.1)", () => {
      const parsed = requestSchema.safeParse({
        requesterEmail: "researcher@howard.edu",
        department: "Biology",
        fundingSource: "research",
        amount: 25000,
        neededBy: validFutureDate,
        priority: "high",
        description: "Sequencing reagents for NSF grant.",
        grantNumber: "NSF-2026-884",
        principalInvestigator: "Sarah Chen",
      });

      expect(parsed.success).toBe(true);
      if (parsed.success) {
        expect(parsed.data.grantNumber).toBe("NSF-2026-884");
        expect(parsed.data.principalInvestigator).toBe("Dr. Sarah Chen");
      }
    });

    it("accepts a valid university-funded request with a program name (F2.3.1)", () => {
      const parsed = requestSchema.safeParse({
        ...baseRequest,
        fundingSource: "university",
        universityProgram: "  Howard   Research   Scholars ",
      });

      expect(parsed.success).toBe(true);
      if (parsed.success) {
        expect(parsed.data.universityProgram).toBe("Howard Research Scholars");
      }
    });

    it("accepts an amount exactly equal to LIMITS.amountMax (F2.1.2)", () => {
      const parsed = requestSchema.safeParse({ ...baseRequest, amount: LIMITS.amountMax });

      expect(parsed.success).toBe(true);
      if (parsed.success) {
        expect(parsed.data.amount).toBe(LIMITS.amountMax);
      }
    });

    it("accepts today's date as the needed-by date (F2.1.2)", () => {
      const parsed = requestSchema.safeParse({ ...baseRequest, neededBy: todayDate });

      expect(parsed.success).toBe(true);
      if (parsed.success) {
        expect(parsed.data.neededBy).toBe(todayDate);
      }
    });
  });

  describe("F2.1.2, F2.1.3 & F2.3.2: Invalid emails, amounts, dates, and lengths", () => {
    it("rejects non-Howard email addresses with a clear error message (F2.1.2, F2.3.2)", () => {
      const parsed = requestSchema.safeParse({
        requesterEmail: "user@gmail.com",
        department: "Chemistry",
        fundingSource: "department",
        amount: 500,
        neededBy: validFutureDate,
        priority: "low",
        description: "Chemicals",
      });

      expect(parsed.success).toBe(false);
      if (!parsed.success) {
        expect(parsed.error.flatten().fieldErrors.requesterEmail?.[0]).toContain("@howard.edu");
      }
    });

    it.each(["user@howard.edu.evil.com", "user@fakehoward.edu"])(
      "rejects look-alike Howard domain %s (F2.1.2, F2.3.2)",
      (requesterEmail) => {
        const fieldErrors = fieldErrorsFor({ ...baseRequest, requesterEmail });

        expect(Object.keys(fieldErrors)).toEqual(["requesterEmail"]);
        expect(fieldErrors.requesterEmail?.[0]).toContain("@howard.edu");
      },
    );

    it("rejects zero, negative, oversized, and 3-decimal amounts (F2.1.2, F2.3.2)", () => {
      expect(hasAtMostTwoDecimals(12.34)).toBe(true);
      expect(hasAtMostTwoDecimals(12.345)).toBe(false);

      const cases: Array<[number, string]> = [
        [0, "Amount must be greater than zero."],
        [-50, "Amount must be greater than zero."],
        [LIMITS.amountMax + 1, "Amount is too large."],
        [99.999, "Amount can have at most 2 decimal places."],
      ];

      for (const [badAmount, expectedMessage] of cases) {
        const fieldErrors = fieldErrorsFor({ ...baseRequest, amount: badAmount });

        expect(Object.keys(fieldErrors)).toEqual(["amount"]);
        expect(fieldErrors.amount).toContain(expectedMessage);
      }
    });

    it("rejects past needed-by dates and malformed date strings (F2.1.2, F2.3.2)", () => {
      const cases: Array<[string, string]> = [
        ["2020-01-01", "Choose today or a future date."],
        [yesterdayDate, "Choose today or a future date."],
        ["not-a-date", "Enter a valid date."],
        ["", "Needed-by date is required."],
      ];

      for (const [badDate, expectedMessage] of cases) {
        const fieldErrors = fieldErrorsFor({
          requesterEmail: "faculty@howard.edu",
          department: "History",
          fundingSource: "department",
          amount: 200,
          neededBy: badDate,
          priority: "low",
          description: "Archive access fee.",
        });

        expect(Object.keys(fieldErrors)).toEqual(["neededBy"]);
        expect(fieldErrors.neededBy).toContain(expectedMessage);
      }
    });
  });

  describe("F2.1.3: Funding-source conditional fields", () => {
    it("requires grant number and PI name for research funding", () => {
      const fieldErrors = fieldErrorsFor({ ...baseRequest, fundingSource: "research" });

      expect(Object.keys(fieldErrors).sort()).toEqual(["grantNumber", "principalInvestigator"]);
      expect(fieldErrors.grantNumber).toContain("Grant number is required for research funding.");
      expect(fieldErrors.principalInvestigator).toContain(
        "PI name is required for research funding.",
      );
    });

    it("rejects a research grant number shorter than three characters", () => {
      const fieldErrors = fieldErrorsFor({
        ...baseRequest,
        fundingSource: "research",
        grantNumber: " AB ",
        principalInvestigator: "Sarah Chen",
      });

      expect(Object.keys(fieldErrors)).toEqual(["grantNumber"]);
      expect(fieldErrors.grantNumber).toContain("Grant number must be at least 3 characters.");
    });

    it.each([
      ["omitted", undefined],
      ["whitespace only", "   "],
    ])("requires a program name for university funding (%s)", (_label, universityProgram) => {
      const fieldErrors = fieldErrorsFor({
        ...baseRequest,
        fundingSource: "university",
        universityProgram,
      });

      expect(Object.keys(fieldErrors)).toEqual(["universityProgram"]);
      expect(fieldErrors.universityProgram).toContain(
        "Program name is required for university funding.",
      );
    });
  });

  describe("F2.3.1: Principal investigator name normalization", () => {
    it.each([
      ["adds the prefix to a plain name", "Sarah Chen", "Dr. Sarah Chen"],
      ["collapses whitespace before adding the prefix", "  Sarah   Chen ", "Dr. Sarah Chen"],
      ["keeps an existing Dr. prefix", "Dr. Sarah Chen", "Dr. Sarah Chen"],
      ["keeps a lowercase dr. prefix", "dr. sarah chen", "dr. sarah chen"],
      ["keeps an uppercase DR. prefix", "DR. Sarah Chen", "DR. Sarah Chen"],
      ["prefixes a name that merely begins with Dr", "Drew Smith", "Dr. Drew Smith"],
    ])("%s", (_label, principalInvestigator, expected) => {
      const parsed = requestSchema.safeParse({
        ...baseRequest,
        fundingSource: "research",
        grantNumber: "NSF-2026-884",
        principalInvestigator,
      });

      expect(parsed.success).toBe(true);
      if (parsed.success) {
        expect(parsed.data.principalInvestigator).toBe(expected);
        expect(parsed.data.principalInvestigator).not.toMatch(/^dr\.?\s+dr\.?\s/i);
      }
    });
  });

  describe("F2.2.2 & F2.3.3: Input sanitization and control-character stripping", () => {
    it("strips ASCII control characters while preserving tabs and newlines in blocks (F2.2.2, F2.3.3)", () => {
      const dirty = "Budget\u0000\u0007 line\u001F item";
      expect(stripControlChars(dirty)).toBe("Budget line item");
      expect(cleanLine("  Multiple   spaces\u0000 here  ")).toBe("Multiple spaces here");
      expect(cleanBlock("Line 1\r\nLine 2\u0000\rLine 3")).toBe("Line 1\nLine 2\nLine 3");
    });
  });
});
