// Deletes the calling user's account: hard-deletes the auth.users row, and every public table's
// `user_id ... on delete cascade` removes the user's synced rows (see supabase/tests/account_deletion.sql).
//
// - POST only; the user id comes solely from the validated bearer token (no request body is read).
// - The service-role key is injected by Supabase into hosted functions and read only from the
//   environment here; nothing is committed or set by hand.
// - Logs carry status codes only: no user id, email or token.
// - Idempotent: a token of an already-deleted user answers 200, so a retry after a lost response works.
import { createClient } from "jsr:@supabase/supabase-js@2.120.0";

function json(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });

  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return json(401, { error: "unauthorized" });

  const url = Deno.env.get("SUPABASE_URL");
  const adminKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !adminKey) return json(500, { error: "misconfigured" });

  const admin = createClient(url, adminKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // Server-validated JWT: the authoritative check (the gateway's verify_jwt is defense in depth).
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data?.user) {
    return error?.code === "user_not_found"
      ? json(200, { deleted: true })
      : json(401, { error: "unauthorized" });
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(data.user.id);
  if (deleteError && deleteError.code !== "user_not_found") {
    console.error("delete_failed", deleteError.status ?? 0);
    return json(500, { error: "delete_failed" });
  }
  return json(200, { deleted: true });
});
