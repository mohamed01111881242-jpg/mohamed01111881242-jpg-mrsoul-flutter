export type PrivateRouter = { baseUrl: URL; token: string };

const BLOCKED_PUBLIC_HOSTS = new Set([
  "router.project-osrm.org",
  "valhalla.openstreetmap.de",
  "valhalla1.openstreetmap.de",
]);

function isPublicRouterHostname(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/^\[|\]$/g, "");
  // A configured router must be an owner-controlled DNS name, not a literal
  // address or a loopback/private/special-use hostname.
  if (!host.includes(".") || host.includes(":")) return false;
  if (/^(?:\d{1,3}\.){3}\d{1,3}$/.test(host)) return false;
  if (
    host === "localhost" ||
    host.endsWith(".localhost") ||
    host.endsWith(".local") ||
    host.endsWith(".internal") ||
    host.endsWith(".test") ||
    host.endsWith(".example") ||
    host.endsWith(".invalid")
  ) return false;
  return true;
}

export function parsePrivateRouter(
  rawUrl: string | undefined,
  rawToken: string | undefined,
): PrivateRouter | null {
  const value = rawUrl?.trim();
  const token = rawToken?.trim();
  if (!value || !token) return null;

  try {
    const baseUrl = new URL(value);
    if (
      baseUrl.protocol !== "https:" ||
      baseUrl.username ||
      baseUrl.password ||
      baseUrl.search ||
      baseUrl.hash ||
      (baseUrl.port !== "" && baseUrl.port !== "443") ||
      !isPublicRouterHostname(baseUrl.hostname) ||
      BLOCKED_PUBLIC_HOSTS.has(baseUrl.hostname.toLowerCase())
    ) return null;

    baseUrl.pathname = baseUrl.pathname.replace(/\/+$/, "") + "/";
    return { baseUrl, token };
  } catch {
    return null;
  }
}
