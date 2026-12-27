# Free private routing setup — Al-Obour pilot

## Privacy rule

Do not send patient, courier, or pharmacy coordinates to public OSRM/Valhalla demo services. The courier billing route must use an OSRM-compatible engine controlled by the project owner and protected by HTTPS plus bearer-token validation.

The proposed `courier-start-delivery` Edge Function fails closed before loading any patient or pharmacy coordinates unless both `ROUTING_SERVICE_URL` and `ROUTING_SERVICE_TOKEN` are configured. It also rejects known public demo hosts and refuses HTTP redirects so a configured router cannot redirect the coordinate-bearing request to another host.

## Zero-subscription option

Use an already-owned, always-on computer to run OSRM with an OpenStreetMap extract covering the pilot area. The software and map data are free; hardware, electricity, internet, and maintenance are not. This avoids a new hosting subscription only if suitable equipment and connectivity already exist.

1. Obtain a suitable OpenStreetMap extract for Greater Cairo / Al-Obour. Do not download or process the whole planet for this pilot.
2. Install Docker Engine on the host.
3. Follow the official OSRM backend MLD workflow: extract, partition, customize, then run `osrm-routed`.
4. Bind OSRM to loopback only (for example `127.0.0.1:5000`).
5. Put a TLS reverse proxy in front of it. Require a long random bearer token and reject all requests without a valid token. Do not expose an unauthenticated OSRM port.
6. Make the protected HTTPS endpoint reachable by Supabase Edge Functions. A free tunnel may be considered if its current terms allow this use; the host must stay online. Never put the token in GitHub or browser code.
7. Set Supabase Edge Function secrets from the project owner's secure dashboard:
   - `ROUTING_SERVICE_URL`: HTTPS base URL, optionally including a path prefix, with no query or fragment.
   - `ROUTING_SERVICE_TOKEN`: long random secret checked by the reverse proxy.
8. Test only with synthetic coordinates. Confirm the endpoint returns OSRM Route API JSON with `code: "Ok"` and `routes[0].distance` in meters.

## Local OSRM command outline

In a directory containing a small `.osm.pbf` extract:

```bash
docker run --rm -t -v "${PWD}:/data" ghcr.io/project-osrm/osrm-backend \
  osrm-extract -p /opt/car.lua /data/greater-cairo.osm.pbf

docker run --rm -t -v "${PWD}:/data" ghcr.io/project-osrm/osrm-backend \
  osrm-partition /data/greater-cairo.osrm

docker run --rm -t -v "${PWD}:/data" ghcr.io/project-osrm/osrm-backend \
  osrm-customize /data/greater-cairo.osrm

docker run --rm -t -i -p 127.0.0.1:5000:5000 -v "${PWD}:/data" \
  ghcr.io/project-osrm/osrm-backend \
  osrm-routed --algorithm mld /data/greater-cairo.osrm
```

Keep the last command bound to loopback. The reverse proxy must forward the route request to the local OSRM service and validate the bearer token before forwarding.

## Release gate

- No routing host, tunnel, URL, token, or Supabase secret is configured.
- The function has not been deployed.
- The PR containing this change is draft and unmerged.
- No live coordinates have been sent to any router.
- Do not enable courier dispatch or create real delivery jobs until the protected endpoint is independently tested and the function is deployed after approval.
- If the host or tunnel is unavailable, fail safely. Do not fall back to straight-line distance, a public demo, or an unapproved paid service.
- Display OpenStreetMap attribution wherever its map data is presented: "© OpenStreetMap contributors".

## References

- OSRM backend and Docker workflow: https://github.com/Project-OSRM/osrm-backend
- OpenStreetMap copyright and attribution: https://www.openstreetmap.org/copyright


## Endpoint validation hardening — 2026-12-26

The Edge Function's URL parser now rejects:
- HTTP, embedded URL credentials, query strings, fragments, and redirects.
- Known public demo router hosts.
- Literal IPv4/IPv6 addresses and single-label hostnames.
- Local/special-use suffixes: `.localhost`, `.local`, `.internal`, `.test`, `.example`, and `.invalid`.
- Non-standard HTTPS ports (only default HTTPS/443 is accepted).

Automated Deno tests cover missing secrets, malformed URL components, known public demos, local/IP-literal endpoints, port restrictions, and valid HTTPS base-path normalization.

This validates configuration shape; it does **not** prove that a DNS name resolves only to public addresses, that the endpoint is owner-controlled, or that the host is reachable. The project owner must still enforce outbound/network restrictions and test the endpoint with synthetic coordinates before configuring secrets.
