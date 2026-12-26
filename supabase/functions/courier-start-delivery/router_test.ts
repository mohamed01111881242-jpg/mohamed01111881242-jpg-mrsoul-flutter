import { parsePrivateRouter } from "./router.ts";

function assert(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

Deno.test("fails closed when URL or token is missing", () => {
  assert(parsePrivateRouter(undefined, "secret") === null, "missing URL must be rejected");
  assert(parsePrivateRouter("https://routes.example.com", undefined) === null, "missing token must be rejected");
  assert(parsePrivateRouter("https://routes.example.com", "   ") === null, "blank token must be rejected");
});

Deno.test("requires HTTPS and rejects URL credentials, query, and fragment", () => {
  assert(parsePrivateRouter("http://router.example.test", "secret") === null, "HTTP must be rejected");
  assert(parsePrivateRouter("https://user:pass@routes.example.com", "secret") === null, "embedded credentials must be rejected");
  assert(parsePrivateRouter("https://routes.example.com/path?x=1", "secret") === null, "query strings must be rejected");
  assert(parsePrivateRouter("https://routes.example.com/path#fragment", "secret") === null, "fragments must be rejected");
});

Deno.test("rejects local, special-use, and IP-literal router endpoints", () => {
  for (const host of [
    "localhost",
    "router.localhost",
    "router.local",
    "router.internal",
    "router.test",
    "127.0.0.1",
    "192.168.1.10",
    "[::1]",
  ]) {
    assert(parsePrivateRouter(`https://${host}`, "secret") === null, `${host} must be rejected`);
  }
  assert(parsePrivateRouter("https://routes.example.com:8443", "secret") === null, "non-standard HTTPS ports must be rejected");
});

Deno.test("rejects known public demo routing hosts", () => {
  for (const host of [
    "router.project-osrm.org",
    "valhalla.openstreetmap.de",
    "valhalla1.openstreetmap.de",
  ]) {
    assert(parsePrivateRouter(`https://${host}`, "secret") === null, `${host} must be rejected`);
  }
});

Deno.test("normalizes a private HTTPS base URL and trims the token", () => {
  const result = parsePrivateRouter(" https://routes.example.com/osrm/// ", " secret-token ");
  assert(result !== null, "valid private HTTPS URL should be accepted");
  assert(result.baseUrl.href === "https://routes.example.com/osrm/", "base path should be normalized");
  assert(result.token === "secret-token", "token should be trimmed");
});
