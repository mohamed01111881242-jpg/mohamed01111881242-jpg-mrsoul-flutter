export function extractBearerToken(header: string | null): string | null {
  const match = (header ?? "").match(/^Bearer\s+(.+)$/i);
  const token = match?.[1]?.trim();
  return token || null;
}
export function validateSupportAgentInput(input: { full_name: unknown; email: unknown; phone: unknown }) {
  const full_name = String(input.full_name ?? "").trim();
  const email = String(input.email ?? "").trim().toLowerCase();
  const phone = String(input.phone ?? "").trim();
  if (full_name.length < 2 || full_name.length > 120) return null;
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return null;
  if (phone.length < 7 || phone.length > 25) return null;
  return { full_name, email, phone };
}
export function isActiveAdmin(profile: { role?: unknown; is_active?: unknown } | null) {
  return profile?.role === "admin" && profile.is_active === true;
}
