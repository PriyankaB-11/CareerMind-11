import { NextResponse } from "next/server";

const MALFORMED_JSON_PATTERNS = [
  "unexpected end of json input",
  "unexpected token",
  "json parse",
];

export function errorResponse(message: string, status: number, details?: Record<string, unknown>) {
  return NextResponse.json({ error: message, ...(details ?? {}) }, { status });
}

export function getErrorMessage(error: unknown): string {
  if (error instanceof Error) {
    return error.message;
  }

  return "";
}

export function isMalformedJsonError(error: unknown): boolean {
  const message = getErrorMessage(error).toLowerCase();
  if (!message) {
    return false;
  }

  if (error instanceof SyntaxError) {
    return true;
  }

  return MALFORMED_JSON_PATTERNS.some((pattern) => message.includes(pattern));
}

export function internalApiError(context: string, error: unknown, fallbackMessage: string) {
  console.error(context, error);

  if (isMalformedJsonError(error)) {
    return errorResponse("Malformed JSON body", 400);
  }

  return errorResponse(fallbackMessage, 500);
}
