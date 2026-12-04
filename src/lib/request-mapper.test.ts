import { describe, expect, it } from "vitest";
import { toEnriched, type ActiveApprovalStage, type DbRow } from "./request-mapper";
import { generateRequestMetadata } from "./request-utils";
import { routeRequest } from "./routing/engine";

const USER_ID = "6f1c2b9e-3a4d-4c5e-9f70-1a2b3c4d5e6f";
const REQUEST_NUMBER = "FR-2026-A1B2C3";
const NOW = new Date("2026-10-16T15:30:00.000Z");

const ROUTING = routeRequest({
  fundingSource: "research",
  amount: 25_000,
  priority: "medium",
  neededBy: "2026-11-15",
  today: NOW,
});

// Valid F4 metadata (no files, so attachmentCount is 0) carrying the routing decision.
const METADATA = generateRequestMetadata({
  userId: USER_ID,
  requestNumber: REQUEST_NUMBER,
  requesterEmail: "researcher@howard.edu",
  department: "Biology",
  fundingSource: "research",
  amount: 25_000,
  priority: "medium",
  neededBy: "2026-11-15",
  routing: ROUTING,
  now: NOW,
  correlationId: "meta-test-0001",
});

const makeRow = (overrides: Partial<DbRow> = {}): DbRow => ({
  id: "11111111-2222-4333-8444-555555555555",
  request_number: REQUEST_NUMBER,
  user_id: USER_ID,
  title: "Sequencing reagents",
  requester_email: "researcher@howard.edu",
  department: "Biology",
  funding_source: "research",
  amount: 25_000,
  needed_by: "2026-11-15",
  priority: "medium",
  description: "Reagents for NSF grant.",
  status: "submitted",
  created_at: "2026-10-16T15:30:00.000Z",
  updated_at: "2026-10-17T09:00:00.000Z",
  routed_to: "research_admin",
  ...overrides,
});

const ACTIVE_STAGE: ActiveApprovalStage = {
  id: "stage-1",
  stageOrder: 1,
  queueId: "research_admin",
  stageName: "Research Office Review",
  startedAt: "2026-10-16T15:30:00.000Z",
  deadlineAt: "2026-10-18T15:30:00.000Z",
  durationHours: 48,
};

describe("toEnriched: request row mapping", () => {
  it("maps a complete row with valid metadata and routing", () => {
    const enriched = toEnriched(
      makeRow({
        metadata: METADATA as Record<string, unknown>,
        request_attachments: [{ count: 2 }],
      }),
    );

    expect(enriched).toEqual({
      uuid: "11111111-2222-4333-8444-555555555555",
      id: REQUEST_NUMBER,
      title: "Sequencing reagents",
      requester: "researcher@howard.edu",
      email: "researcher@howard.edu",
      department: "Biology",
      fundingType: "R",
      amount: 25_000,
      status: "Submitted",
      submittedAt: "2026-10-16",
      createdAt: "2026-10-16T15:30:00.000Z",
      updatedAt: "2026-10-17",
      description: "Reagents for NSF grant.",
      attachments: 2,
      priority: "Medium",
      neededBy: "2026-11-15",
      routedTo: "research_admin",
      routing: ROUTING,
      metadata: METADATA,
      userId: USER_ID,
      activeStage: null,
    });
  });

  it.each([
    ["department", "Department"],
    ["research", "R"],
    ["university", "U"],
  ] as const)("maps funding source %s to %s", (funding_source, expected) => {
    expect(toEnriched(makeRow({ funding_source })).fundingType).toBe(expected);
  });

  it.each([
    ["submitted", "Submitted"],
    ["under_review", "Under Review"],
    ["approved", "Approved"],
    ["rejected", "Rejected"],
    ["completed", "Completed"],
  ] as const)("maps status %s to %s", (status, expected) => {
    expect(toEnriched(makeRow({ status })).status).toBe(expected);
  });

  it.each([
    ["low", "Low"],
    ["medium", "Medium"],
    ["high", "High"],
  ] as const)("maps priority %s to %s", (priority, expected) => {
    expect(toEnriched(makeRow({ priority })).priority).toBe(expected);
  });

  it("converts a numeric-string amount to a number", () => {
    const enriched = toEnriched(makeRow({ amount: "1450.75" }));

    expect(enriched.amount).toBe(1450.75);
    expect(typeof enriched.amount).toBe("number");
  });

  describe("dates", () => {
    it("truncates created_at and updated_at to YYYY-MM-DD and keeps the full createdAt", () => {
      const enriched = toEnriched(
        makeRow({
          created_at: "2026-10-16T23:45:00.000Z",
          updated_at: "2026-10-18T02:10:00.000Z",
        }),
      );

      expect(enriched.submittedAt).toBe("2026-10-16");
      expect(enriched.createdAt).toBe("2026-10-16T23:45:00.000Z");
      expect(enriched.updatedAt).toBe("2026-10-18");
    });

    it("falls back to created_at when updated_at is missing", () => {
      const row = { ...makeRow(), updated_at: undefined as unknown as string };

      expect(toEnriched(row).updatedAt).toBe("2026-10-16");
    });
  });

  describe("attachment count", () => {
    it("prefers the joined attachment count over metadata", () => {
      const enriched = toEnriched(
        makeRow({ request_attachments: [{ count: 4 }], metadata: { attachmentCount: 9 } }),
      );

      expect(enriched.attachments).toBe(4);
    });

    it("keeps a joined count of zero instead of falling back to metadata", () => {
      const enriched = toEnriched(
        makeRow({ request_attachments: [{ count: 0 }], metadata: { attachmentCount: 9 } }),
      );

      expect(enriched.attachments).toBe(0);
    });

    it("uses metadata attachmentCount when the join array is empty", () => {
      const enriched = toEnriched(
        makeRow({ request_attachments: [], metadata: { attachmentCount: 3 } }),
      );

      expect(enriched.attachments).toBe(3);
    });

    it("defaults to zero when neither join nor metadata provides a count", () => {
      expect(toEnriched(makeRow()).attachments).toBe(0);
    });
  });

  describe("metadata and routing", () => {
    it("returns null routing and metadata for older rows without metadata", () => {
      const enriched = toEnriched(makeRow({ metadata: undefined }));

      expect(enriched.routing).toBeNull();
      expect(enriched.metadata).toBeNull();
    });

    it("keeps valid routing while rejecting incomplete F4 metadata", () => {
      const enriched = toEnriched(makeRow({ metadata: { routing: ROUTING, attachmentCount: 1 } }));

      expect(enriched.routing).toEqual(ROUTING);
      expect(enriched.metadata).toBeNull();
      expect(enriched.attachments).toBe(1);
    });
  });

  describe("requester", () => {
    it("uses the requester email when no fallback name is given", () => {
      expect(toEnriched(makeRow()).requester).toBe("researcher@howard.edu");
    });

    it("uses the fallback name when one is given, keeping email separate", () => {
      const enriched = toEnriched(makeRow(), "Dr. Sarah Chen");

      expect(enriched.requester).toBe("Dr. Sarah Chen");
      expect(enriched.email).toBe("researcher@howard.edu");
    });
  });

  describe("active stage and owner", () => {
    it("defaults activeStage to null", () => {
      expect(toEnriched(makeRow()).activeStage).toBeNull();
    });

    it("passes the provided active stage through unchanged", () => {
      expect(toEnriched(makeRow(), undefined, ACTIVE_STAGE).activeStage).toBe(ACTIVE_STAGE);
    });

    it("maps a missing user_id to null", () => {
      const row = { ...makeRow(), user_id: undefined as unknown as string };

      expect(toEnriched(row).userId).toBeNull();
    });
  });
});
