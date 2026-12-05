import { supabase } from "@/integrations/supabase/client";
import type { RequestStatus } from "@/lib/mock-data";
import type { DbRow } from "@/lib/request-mapper";
import {
  getExpectedDatabaseStatus,
  getNextDatabaseStatus,
  requestStatusErrorMessage,
  type RequestStatusAction,
} from "@/lib/request-status-management";

export type UpdatedRequestStatus = {
  id: string;
  status: DbRow["status"];
};

/** Persist one guarded transition; F5/F10/F11 database triggers react to it. */
export async function updateFinancialRequestStatus(params: {
  requestId: string;
  currentStatus: RequestStatus;
  action: RequestStatusAction;
}): Promise<UpdatedRequestStatus> {
  const nextStatus = getNextDatabaseStatus(params.currentStatus, params.action);
  if (!nextStatus) throw new Error("This status change is not allowed by the approval workflow.");

  const { data, error } = await supabase
    .from("financial_requests")
    .update({ status: nextStatus })
    .eq("id", params.requestId)
    .eq("status", getExpectedDatabaseStatus(params.currentStatus))
    .select("id, status")
    .maybeSingle();

  if (error) throw new Error(requestStatusErrorMessage(error));
  if (!data) {
    throw new Error("This request changed or is no longer available. Refresh and try again.");
  }
  return data;
}
