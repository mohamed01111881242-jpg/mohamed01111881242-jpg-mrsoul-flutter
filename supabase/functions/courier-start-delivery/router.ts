export type PrivateRouter = { baseUrl: URL; token: string };

const BLOCKED_PUBLIC_HOSTS = new Set([
  "router.project-osrm.org",
  "valhalla.openstreetmap.de",
  "valhalla1.openstreetmap.de",
]);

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
      BLOCKED_PUBLIC_HOSTS.has(baseUrl.hostname.toLowerCase())
    ) return null;

    baseUrl.pathname = baseUrl.pathname.replace(/\/+$/, "") + "/";
    return { baseUrl, token };
  } catch {
    return null;
  }
}
