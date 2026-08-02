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

function serverClients(request: Request) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey =
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    throw new Error(
      "Die Serverkonfiguration ist unvollständig.",
    );
  }

  const authorization =
    request.headers.get("Authorization");

  if (!authorization?.startsWith("Bearer ")) {
    return null;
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

  return { userClient, adminClient };
}

async function requireAdmin(
  request: Request,
) {
  const clients = serverClients(request);

  if (!clients) {
    return {
      response: jsonResponse(
        {
          success: false,
          error: "Nicht angemeldet.",
        },
        401,
      ),
    };
  }

  const { userClient, adminClient } = clients;

  const {
    data: { user },
    error: userError,
  } = await userClient.auth.getUser();

  if (userError || !user) {
    return {
      response: jsonResponse(
        {
          success: false,
          error: "Nicht angemeldet.",
        },
        401,
      ),
    };
  }

  const { data: profile, error: profileError } =
    await adminClient
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();

  if (
    profileError ||
    profile?.role !== "admin"
  ) {
    return {
      response: jsonResponse(
        {
          success: false,
          error:
            "Nur Administratoren dürfen diese Aktion ausführen.",
        },
        403,
      ),
    };
  }

  return {
    user,
    userClient,
    adminClient,
  };
}


const allowedRoles = new Set([
  "admin",
  "store_manager",
  "employee",
]);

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
    const access = await requireAdmin(request);

    if ("response" in access) {
      return access.response;
    }

    const { adminClient } = access;
    const body = await request.json();

    const email =
      String(body.email ?? "")
        .trim()
        .toLowerCase();
    const password =
      String(body.password ?? "");
    const fullName =
      String(body.full_name ?? "").trim();
    const roleId =
      String(body.role_id ?? "").trim();
    const storeId =
      body.store_id == null
        ? null
        : String(body.store_id).trim();

    if (
      !email ||
      !password ||
      !fullName ||
      !roleId
    ) {
      return jsonResponse(
        {
          success: false,
          error:
            "Name, E-Mail, Passwort und Rolle sind erforderlich.",
        },
        400,
      );
    }

    if (password.length < 8) {
      return jsonResponse(
        {
          success: false,
          error:
            "Das Passwort muss mindestens 8 Zeichen haben.",
        },
        400,
      );
    }

    if (!allowedRoles.has(roleId)) {
      return jsonResponse(
        {
          success: false,
          error: "Ungültige Rolle.",
        },
        400,
      );
    }

    if (
      roleId !== "admin" &&
      (!storeId || storeId.length === 0)
    ) {
      return jsonResponse(
        {
          success: false,
          error:
            "Für Store Manager und Mitarbeiter ist ein Store erforderlich.",
        },
        400,
      );
    }

    const { data, error: createError } =
      await adminClient.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: {
          full_name: fullName,
          role: roleId,
        },
      });

    if (createError || !data.user) {
      return jsonResponse(
        {
          success: false,
          error:
            createError?.message ??
            "Benutzer konnte nicht angelegt werden.",
        },
        400,
      );
    }

    const userId = data.user.id;

    const { error: profileError } =
      await adminClient
        .from("profiles")
        .upsert({
          id: userId,
          email,
          full_name: fullName,
          role: roleId,
          default_store_id:
            roleId === "admin" ? null : storeId,
        });

    if (profileError) {
      await adminClient.auth.admin.deleteUser(
        userId,
      );

      return jsonResponse(
        {
          success: false,
          error: profileError.message,
        },
        400,
      );
    }

    if (roleId === "admin") {
      const { error } = await adminClient
        .from("user_global_roles")
        .insert({
          user_id: userId,
          role_id: "admin",
        });

      if (error) {
        await adminClient.auth.admin.deleteUser(
          userId,
        );

        return jsonResponse(
          {
            success: false,
            error: error.message,
          },
          400,
        );
      }
    } else {
      const { error } = await adminClient
        .from("user_store_roles")
        .insert({
          user_id: userId,
          store_id: storeId,
          role_id: roleId,
        });

      if (error) {
        await adminClient.auth.admin.deleteUser(
          userId,
        );

        return jsonResponse(
          {
            success: false,
            error: error.message,
          },
          400,
        );
      }
    }

    return jsonResponse(
      {
        success: true,
        user: {
          id: userId,
          email,
          full_name: fullName,
          role: roleId,
          store_id:
            roleId === "admin" ? null : storeId,
        },
      },
      201,
    );
  } catch (error) {
    console.error("create-employee:", error);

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
