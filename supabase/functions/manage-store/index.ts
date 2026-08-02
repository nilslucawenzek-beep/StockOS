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

    const { data: permitted, error: permissionError } =
      await userClient.rpc(
        "has_permission",
        {
          requested_permission: "stores.write",
          requested_store: null,
        },
      );

    if (permissionError || permitted !== true) {
      return jsonResponse(
        {
          success: false,
          error:
            "Keine Berechtigung zur Store-Verwaltung.",
        },
        403,
      );
    }

    const body = await request.json();
    const action = String(body.action ?? "").trim();

    if (action === "create") {
      return await createStore(adminClient, body);
    }

    if (action === "update") {
      return await updateStore(adminClient, body);
    }

    if (action === "set-active") {
      return await setStoreActive(
        adminClient,
        body,
      );
    }

    if (action === "delete") {
      return await deleteStore(
        adminClient,
        body,
      );
    }

    return jsonResponse(
      {
        success: false,
        error: "Unbekannte Store-Aktion.",
      },
      400,
    );
  } catch (error) {
    console.error("manage-store error:", error);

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

async function createStore(
  adminClient: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const name =
    String(body.name ?? "").trim();

  if (name.length < 2) {
    return jsonResponse(
      {
        success: false,
        error:
          "Der Store-Name muss mindestens 2 Zeichen haben.",
      },
      400,
    );
  }

  const { data: existing } = await adminClient
    .from("stores")
    .select("id")
    .ilike("name", name)
    .maybeSingle();

  if (existing) {
    return jsonResponse(
      {
        success: false,
        error:
          "Ein Store mit diesem Namen existiert bereits.",
      },
      409,
    );
  }

  const { data, error } = await adminClient
    .from("stores")
    .insert({
      name,
      is_active: true,
      updated_at: new Date().toISOString(),
    })
    .select(
      "id, name, is_active, created_at, updated_at",
    )
    .single();

  if (error) {
    return jsonResponse(
      {
        success: false,
        error: error.message,
      },
      400,
    );
  }

  return jsonResponse(
    {
      success: true,
      store: data,
    },
    201,
  );
}

async function updateStore(
  adminClient: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const storeId =
    String(body.store_id ?? "").trim();

  const name =
    String(body.name ?? "").trim();

  if (!storeId || name.length < 2) {
    return jsonResponse(
      {
        success: false,
        error:
          "Store-ID und ein gültiger Name sind erforderlich.",
      },
      400,
    );
  }

  const { data: duplicate } = await adminClient
    .from("stores")
    .select("id")
    .ilike("name", name)
    .neq("id", storeId)
    .maybeSingle();

  if (duplicate) {
    return jsonResponse(
      {
        success: false,
        error:
          "Ein anderer Store verwendet bereits diesen Namen.",
      },
      409,
    );
  }

  const { data, error } = await adminClient
    .from("stores")
    .update({
      name,
      updated_at: new Date().toISOString(),
    })
    .eq("id", storeId)
    .select(
      "id, name, is_active, created_at, updated_at",
    )
    .maybeSingle();

  if (error) {
    return jsonResponse(
      {
        success: false,
        error: error.message,
      },
      400,
    );
  }

  if (!data) {
    return jsonResponse(
      {
        success: false,
        error: "Store wurde nicht gefunden.",
      },
      404,
    );
  }

  return jsonResponse(
    {
      success: true,
      store: data,
    },
    200,
  );
}

async function setStoreActive(
  adminClient: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const storeId =
    String(body.store_id ?? "").trim();

  const isActive = body.is_active;

  if (
    !storeId ||
    typeof isActive !== "boolean"
  ) {
    return jsonResponse(
      {
        success: false,
        error:
          "Store-ID und Aktivstatus sind erforderlich.",
      },
      400,
    );
  }

  if (!isActive) {
    const { count } = await adminClient
      .from("stores")
      .select("id", {
        count: "exact",
        head: true,
      })
      .eq("is_active", true);

    if ((count ?? 0) <= 1) {
      return jsonResponse(
        {
          success: false,
          error:
            "Der letzte aktive Store kann nicht deaktiviert werden.",
        },
        400,
      );
    }
  }

  const { data, error } = await adminClient
    .from("stores")
    .update({
      is_active: isActive,
      updated_at: new Date().toISOString(),
    })
    .eq("id", storeId)
    .select(
      "id, name, is_active, created_at, updated_at",
    )
    .maybeSingle();

  if (error) {
    return jsonResponse(
      {
        success: false,
        error: error.message,
      },
      400,
    );
  }

  if (!data) {
    return jsonResponse(
      {
        success: false,
        error: "Store wurde nicht gefunden.",
      },
      404,
    );
  }

  return jsonResponse(
    {
      success: true,
      store: data,
    },
    200,
  );
}


async function deleteStore(
  adminClient: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const storeId =
    String(body.store_id ?? "").trim();

  if (!storeId) {
    return jsonResponse(
      {
        success: false,
        error: "Die Store-ID fehlt.",
      },
      400,
    );
  }

  const { data: store, error: storeError } =
    await adminClient
      .from("stores")
      .select("id, name, is_active")
      .eq("id", storeId)
      .maybeSingle();

  if (storeError) {
    return jsonResponse(
      {
        success: false,
        error: storeError.message,
      },
      400,
    );
  }

  if (!store) {
    return jsonResponse(
      {
        success: false,
        error: "Store wurde nicht gefunden.",
      },
      404,
    );
  }

  const { count: profileCount, error: profileCountError } =
    await adminClient
      .from("profiles")
      .select("id", {
        count: "exact",
        head: true,
      })
      .eq("default_store_id", storeId);

  if (profileCountError) {
    return jsonResponse(
      {
        success: false,
        error: profileCountError.message,
      },
      400,
    );
  }

  const {
    count: storeRoleCount,
    error: storeRoleCountError,
  } = await adminClient
    .from("user_store_roles")
    .select("user_id", {
      count: "exact",
      head: true,
    })
    .eq("store_id", storeId);

  if (storeRoleCountError) {
    return jsonResponse(
      {
        success: false,
        error: storeRoleCountError.message,
      },
      400,
    );
  }

  if (
    (profileCount ?? 0) > 0 ||
    (storeRoleCount ?? 0) > 0
  ) {
    return jsonResponse(
      {
        success: false,
        error:
          "Der Store kann nicht gelöscht werden, solange Mitarbeiter zugeordnet sind.",
      },
      409,
    );
  }

  if (store.is_active) {
    const { count: activeStoreCount } = await adminClient
      .from("stores")
      .select("id", {
        count: "exact",
        head: true,
      })
      .eq("is_active", true);

    if ((activeStoreCount ?? 0) <= 1) {
      return jsonResponse(
        {
          success: false,
          error:
            "Der letzte aktive Store kann nicht gelöscht werden.",
        },
        400,
      );
    }
  }

  const { error: deleteError } = await adminClient
    .from("stores")
    .delete()
    .eq("id", storeId);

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
      deleted_store: {
        id: store.id,
        name: store.name,
      },
    },
    200,
  );
}