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

    if (!employeeId) {
      return jsonResponse(
        {
          success: false,
          error: "Die Mitarbeiter-ID fehlt.",
        },
        400,
      );
    }

    if (employeeId === caller.id) {
      return jsonResponse(
        {
          success: false,
          error:
            "Du kannst deinen eigenen Benutzer nicht löschen.",
        },
        400,
      );
    }

    const { data: target, error: targetError } =
      await adminClient
        .from("profiles")
        .select("role")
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

    if (target.role === "admin") {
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
              "Der letzte Administrator kann nicht gelöscht werden.",
          },
          400,
        );
      }
    }

    const { error } =
      await adminClient.auth.admin.deleteUser(
        employeeId,
      );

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
        deleted_user_id: employeeId,
      },
      200,
    );
  } catch (error) {
    console.error("delete-employee:", error);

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
