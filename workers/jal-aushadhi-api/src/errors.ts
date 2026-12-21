export class ApiError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
    public readonly extras?: Record<string, unknown>,
  ) {
    super(message);
    this.name = "ApiError";
  }
}

export function errorResponse(err: unknown): Response {
  if (err instanceof ApiError) {
    const headers: HeadersInit = { "Content-Type": "application/json" };
    if (err.status === 429 && typeof err.extras?.["retryAfterSeconds"] === "number") {
      headers["Retry-After"] = String(Math.max(1, Math.ceil(err.extras["retryAfterSeconds"])));
    }
    return new Response(
      JSON.stringify({
        error: {
          code: err.code,
          message: err.message,
          ...(err.extras ?? {}),
        },
      }),
      { status: err.status, headers },
    );
  }

  console.error(JSON.stringify({ level: "error", event: "unhandled_error", message: String(err) }));
  return new Response(
    JSON.stringify({
      error: {
        code: "internal_error",
        message: "Internal server error",
      },
    }),
    { status: 500, headers: { "Content-Type": "application/json" } },
  );
}

export function jsonOk(data: unknown, status = 200): Response {
  return Response.json(data, { status });
}
