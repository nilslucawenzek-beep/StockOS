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

    const { user: caller, adminClient } = access;
    const body = await request.json();

    const employeeId =
      String(body.employee_id ?? "").trim();
    const email =
      String(body.email ?? "")
        .trim()
        .toLowerCase();
    const fullName =
      String(body.full_name ?? "").trim();
    const roleId =
      String(body.role_id ?? "").trim();
    const storeId =
      body.store_id == null
        ? null
        : String(body.store_id).trim();

    if (
      !employeeId ||
      !email ||
      !fullName ||
      !roleId
    ) {
      return jsonResponse(
        {
          success: false,
          error:
            "Mitarbeiter-ID, Name, E-Mail und Rolle sind erforderlich.",
        },
        400,
      );
    }

    if (!email.includes("@")) {
      return jsonResponse(
        {
          success: false,
          error:
            "Bitte eine gültige E-Mail-Adresse eingeben.",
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

    const { data: target, error: targetError } =
      await adminClient
        .from("profiles")
        .select(
          "id, email, full_name, role, default_store_id",
        )
        .eq("id", employeeId)
        .maybeSingle();

    if (targetError) {
      return jsonResponse(
        {
          success: false,
          error: targetError.message,
        },
        400,
      );
    }

    if (!target) {
      return jsonResponse(
        {
          success: false,
          error:
            "Der Mitarbeiter wurde nicht gefunden.",
        },
        404,
      );
    }

    if (
      employeeId === caller.id &&
      roleId !== "admin"
    ) {
      return jsonResponse(
        {
          success: false,
          error:
            "Du kannst dir selbst die Adminrolle nicht entziehen.",
        },
        400,
      );
    }

    if (
      target.role === "admin" &&
      roleId !== "admin"
    ) {
      const {
        count,
        error: countError,
      } = await adminClient
        .from("profiles")
        .select("id", {
          count: "exact",
          head: true,
        })
        .eq("role", "admin");

      if (countError) {
        return jsonResponse(
          {
            success: false,
            error:
              "Die Administratoren konnten nicht geprüft werden.",
          },
          500,
        );
      }

      if ((count ?? 0) <= 1) {
        return jsonResponse(
          {
            success: false,
            error:
              "Der letzte Administrator kann nicht herabgestuft werden.",
          },
          400,
        );
      }
    }

    const authUpdate =
      await adminClient.auth.admin.updateUserById(
        employeeId,
        {
          email,
          email_confirm: true,
          user_metadata: {
            full_name: fullName,
            role: roleId,
          },
        },
      );

    if (authUpdate.error) {
      return jsonResponse(
        {
          success: false,
          error: authUpdate.error.message,
        },
        400,
      );
    }

    const { error: profileError } =
      await adminClient
        .from("profiles")
        .update({
          email,
          full_name: fullName,
          role: roleId,
          default_store_id:
            roleId === "admin" ? null : storeId,
        })
        .eq("id", employeeId);

    if (profileError) {
      return jsonResponse(
        {
          success: false,
          error: profileError.message,
        },
        400,
      );
    }

    await adminClient
      .from("user_global_roles")
      .delete()
      .eq("user_id", employeeId);

    await adminClient
      .from("user_store_roles")
      .delete()
      .eq("user_id", employeeId);

    if (roleId === "admin") {
      const { error } = await adminClient
        .from("user_global_roles")
        .insert({
          user_id: employeeId,
          role_id: "admin",
        });

      if (error) {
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
          user_id: employeeId,
          store_id: storeId,
          role_id: roleId,
        });

      if (error) {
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
          id: employeeId,
          email,
          full_name: fullName,
          role: roleId,
          store_id:
            roleId === "admin" ? null : storeId,
        },
      },
      200,
    );
  } catch (error) {
    console.error("update-employee:", error);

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
