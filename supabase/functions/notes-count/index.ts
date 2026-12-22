Deno.serve(async (request: Request) => {
  const headers = { "Cache-Control": "no-store" };

  if (request.method !== "GET") {
    return new Response("Method not allowed", {
      status: 405,
      headers: { ...headers, Allow: "GET" },
    });
  }

  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) {
    return new Response("Database configuration missing", { status: 500, headers });
  }

  try {
    const response = await fetch(new URL("/rest/v1/notes?select=id&limit=1", url), {
      method: "HEAD",
      headers: {
        apikey: key,
        Authorization: `Bearer ${key}`,
        Prefer: "count=exact",
      },
      signal: AbortSignal.timeout(10000),
    });
    const count = response.headers.get("content-range")?.match(/\/(\d+)$/)?.[1];
    if (!response.ok || count === undefined) {
      return new Response("Could not count notes", { status: 502, headers });
    }
    return new Response(`${count}\n`, {
      headers: { ...headers, "Content-Type": "text/plain; charset=utf-8" },
    });
  } catch {
    return new Response("Could not reach the database", { status: 502, headers });
  }
});
