import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(
  body: Record<string, unknown>,
  status: number,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

function normalizeRoleId(value: unknown): string {
  return String(value ?? "")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "_")
    .replace(/^_+|_+$/g, "");
}

function permissionIdsFromBody(
  value: unknown,
): string[] {
  if (!Array.isArray(value)) {
    return [];
  }

  return [...new Set(
    value
      .map((item) => String(item).trim())
      .filter((item) => item.length > 0),
  )];
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", {
      headers: corsHeaders,
    });
  }

  if (request.method !== "POST") {
    return jsonResponse(
      {
        success: false,
        error: "Nur POST-Anfragen sind erlaubt.",
      },
      405,
    );
  }

  try {
    const supabaseUrl =
      Deno.env.get("SUPABASE_URL");
    const anonKey =
      Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey =
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

    if (
      !supabaseUrl ||
      !anonKey ||
      !serviceRoleKey
    ) {
      return jsonResponse(
        {
          success: false,
          error:
            "Die Serverkonfiguration ist unvollständig.",
        },
        500,
      );
    }

    const authorization =
      request.headers.get("Authorization");

    if (!authorization?.startsWith("Bearer ")) {
      return jsonResponse(
        {
          success: false,
          error: "Nicht angemeldet.",
        },
        401,
      );
    }

    const userClient = createClient(
      supabaseUrl,
      anonKey,
      {
        global: {
          headers: {
            Authorization: authorization,
          },
        },
        auth: {
          autoRefreshToken: false,
          persistSession: false,
          detectSessionInUrl: false,
        },
      },
    );

    const adminClient = createClient(
      supabaseUrl,
      serviceRoleKey,
      {
        auth: {
          autoRefreshToken: false,
          persistSession: false,
          detectSessionInUrl: false,
        },
      },
    );

    const {
      data: { user },
      error: userError,
    } = await userClient.auth.getUser();

    if (userError || !user) {
      return jsonResponse(
        {
          success: false,
          error: "Nicht angemeldet.",
        },
        401,
      );
    }

    const {
      data: callerProfile,
      error: callerProfileError,
    } = await adminClient
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();

    if (
      callerProfileError ||
      callerProfile?.role !== "admin"
    ) {
      return jsonResponse(
        {
          success: false,
          error:
            "Nur Administratoren dürfen Rollen verwalten.",
        },
        403,
      );
    }

    const body = await request.json();
    const action = String(body.action ?? "").trim();

    switch (action) {
      case "create":
        return await createRole(
          adminClient,
          body,
        );

      case "update":
        return await updateRole(
          adminClient,
          body,
        );

      case "delete":
        return await deleteRole(
          adminClient,
          body,
        );

      default:
        return jsonResponse(
          {
            success: false,
            error: "Unbekannte Rollen-Aktion.",
          },
          400,
        );
    }
  } catch (error) {
    console.error("manage-role error:", error);

    return jsonResponse(
      {
        success: false,
        error:
          error instanceof Error
            ? error.message
            : "Unbekannter Serverfehler.",
      },
      500,
    );
  }
});

async function validatePermissionIds(
  adminClient: ReturnType<typeof createClient>,
  permissionIds: string[],
): Promise<string | null> {
  if (permissionIds.length === 0) {
    return null;
  }

  const { data, error } = await adminClient
    .from("app_permissions")
    .select("id")
    .in("id", permissionIds);

  if (error) {
    return error.message;
  }

  if ((data?.length ?? 0) !== permissionIds.length) {
    return "Mindestens eine Berechtigung ist ungültig.";
  }

  return null;
}

async function replaceRolePermissions(
  adminClient: ReturnType<typeof createClient>,
  roleId: string,
  permissionIds: string[],
): Promise<string | null> {
  const { error: deleteError } = await adminClient
    .from("role_permissions")
    .delete()
    .eq("role_id", roleId);

  if (deleteError) {
    return deleteError.message;
  }

  if (permissionIds.length === 0) {
    return null;
  }

  const rows = permissionIds.map(
    (permissionId) => ({
      role_id: roleId,
      permission_id: permissionId,
    }),
  );

  const { error: insertError } = await adminClient
    .from("role_permissions")
    .insert(rows);

  return insertError?.message ?? null;
}

async function createRole(
  adminClient: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const roleId = normalizeRoleId(body.role_id);
  const name = String(body.name ?? "").trim();
  const description =
    String(body.description ?? "").trim();
  const permissionIds =
    permissionIdsFromBody(body.permission_ids);

  if (roleId.length < 2 || name.length < 2) {
    return jsonResponse(
      {
        success: false,
        error:
          "Rollen-ID und Name müssen mindestens 2 Zeichen haben.",
      },
      400,
    );
  }

  const permissionError =
    await validatePermissionIds(
      adminClient,
      permissionIds,
    );

  if (permissionError) {
    return jsonResponse(
      {
        success: false,
        error: permissionError,
      },
      400,
    );
  }

  const { data: existing } = await adminClient
    .from("app_roles")
    .select("id")
    .eq("id", roleId)
    .maybeSingle();

  if (existing) {
    return jsonResponse(
      {
        success: false,
        error:
          "Eine Rolle mit dieser ID existiert bereits.",
      },
      409,
    );
  }

  const { error: roleError } = await adminClient
    .from("app_roles")
    .insert({
      id: roleId,
      name,
      description,
      is_system: false,
    });

  if (roleError) {
    return jsonResponse(
      {
        success: false,
        error: roleError.message,
      },
      400,
    );
  }

  const assignmentError =
    await replaceRolePermissions(
      adminClient,
      roleId,
      permissionIds,
    );

  if (assignmentError) {
    await adminClient
      .from("app_roles")
      .delete()
      .eq("id", roleId);

    return jsonResponse(
      {
        success: false,
        error: assignmentError,
      },
      400,
    );
  }

  return jsonResponse(
    {
      success: true,
      role: {
        id: roleId,
        name,
        description,
        is_system: false,
        permission_ids: permissionIds,
      },
    },
    201,
  );
}

async function updateRole(
  adminClient: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const roleId = normalizeRoleId(body.role_id);
  const name = String(body.name ?? "").trim();
  const description =
    String(body.description ?? "").trim();
  const permissionIds =
    permissionIdsFromBody(body.permission_ids);

  if (!roleId || name.length < 2) {
    return jsonResponse(
      {
        success: false,
        error:
          "Rollen-ID und ein gültiger Name sind erforderlich.",
      },
      400,
    );
  }

  const permissionError =
    await validatePermissionIds(
      adminClient,
      permissionIds,
    );

  if (permissionError) {
    return jsonResponse(
      {
        success: false,
        error: permissionError,
      },
      400,
    );
  }

  const { data: role, error: roleReadError } =
    await adminClient
      .from("app_roles")
      .select("id, is_system")
      .eq("id", roleId)
      .maybeSingle();

  if (roleReadError) {
    return jsonResponse(
      {
        success: false,
        error: roleReadError.message,
      },
      400,
    );
  }

  if (!role) {
    return jsonResponse(
      {
        success: false,
        error: "Rolle wurde nicht gefunden.",
      },
      404,
    );
  }

  if (
    roleId === "admin" &&
    !permissionIds.includes("settings.write")
  ) {
    return jsonResponse(
      {
        success: false,
        error:
          "Der Adminrolle darf settings.write nicht entzogen werden.",
      },
      400,
    );
  }

  const { error: roleUpdateError } =
    await adminClient
      .from("app_roles")
      .update({
        name,
        description,
      })
      .eq("id", roleId);

  if (roleUpdateError) {
    return jsonResponse(
      {
        success: false,
        error: roleUpdateError.message,
      },
      400,
    );
  }

  const assignmentError =
    await replaceRolePermissions(
      adminClient,
      roleId,
      permissionIds,
    );

  if (assignmentError) {
    return jsonResponse(
      {
        success: false,
        error: assignmentError,
      },
      400,
    );
  }

  return jsonResponse(
    {
      success: true,
      role: {
        id: roleId,
        name,
        description,
        is_system: role.is_system,
        permission_ids: permissionIds,
      },
    },
    200,
  );
}

async function deleteRole(
  adminClient: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const roleId = normalizeRoleId(body.role_id);

  if (!roleId) {
    return jsonResponse(
      {
        success: false,
        error: "Die Rollen-ID fehlt.",
      },
      400,
    );
  }

  const { data: role, error: roleError } =
    await adminClient
      .from("app_roles")
      .select("id, name, is_system")
      .eq("id", roleId)
      .maybeSingle();

  if (roleError) {
    return jsonResponse(
      {
        success: false,
        error: roleError.message,
      },
      400,
    );
  }

  if (!role) {
    return jsonResponse(
      {
        success: false,
        error: "Rolle wurde nicht gefunden.",
      },
      404,
    );
  }

  if (role.is_system) {
    return jsonResponse(
      {
        success: false,
        error:
          "Systemrollen können nicht gelöscht werden.",
      },
      400,
    );
  }

  const {
    count: globalCount,
    error: globalCountError,
  } = await adminClient
    .from("user_global_roles")
    .select("user_id", {
      count: "exact",
      head: true,
    })
    .eq("role_id", roleId);

  if (globalCountError) {
    return jsonResponse(
      {
        success: false,
        error: globalCountError.message,
      },
      400,
    );
  }

  const {
    count: storeCount,
    error: storeCountError,
  } = await adminClient
    .from("user_store_roles")
    .select("user_id", {
      count: "exact",
      head: true,
    })
    .eq("role_id", roleId);

  if (storeCountError) {
    return jsonResponse(
      {
        success: false,
        error: storeCountError.message,
      },
      400,
    );
  }

  if (
    (globalCount ?? 0) > 0 ||
    (storeCount ?? 0) > 0
  ) {
    return jsonResponse(
      {
        success: false,
        error:
          "Die Rolle kann nicht gelöscht werden, solange sie Benutzern zugewiesen ist.",
      },
      409,
    );
  }

  const { error: deleteError } = await adminClient
    .from("app_roles")
    .delete()
    .eq("id", roleId);

  if (deleteError) {
    return jsonResponse(
      {
        success: false,
        error: deleteError.message,
      },
      400,
    );
  }

  return jsonResponse(
    {
      success: true,
      deleted_role: {
        id: role.id,
        name: role.name,
      },
    },
    200,
  );
}