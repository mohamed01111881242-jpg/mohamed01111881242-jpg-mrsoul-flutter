# Free private routing setup (Al-Obour pilot)

## Goal and privacy rule

The courier billing route must be calculated by an OSRM-compatible routing engine that the project owner controls. Do not use `router.project-osrm.org`, public Valhalla demo servers, or any other public demo endpoint for patient, courier, or pharmacy coordinates.

The Edge Function now fails closed before reading delivery coordinates unless both `ROUTING_SERVICE_URL` and `ROUTING_SERVICE_TOKEN` are configured. It sends coordinates only to the configured HTTPS endpoint and requires a matching bearer-token check at that endpoint.

## Zero-subscription approach

Use the project's open-source OSRM engine with OpenStreetMap data on an already-owned, always-on computer. Software and map data are free; electricity, internet, hardware, and maintenance are not magically free. This is zero additional hosting spend only if suitable hardware and internet are already available.

1. Download an OpenStreetMap extract covering the pilot service area (start with Greater Cairo / Al-Obour where a suitable extract is available). Keep the extract updated periodically.
2. Install Docker Engine on the computer.
3. Follow the official OSRM backend MLD instructions to extract, partition, customize, and run the driving graph. Do not process the whole planet for this pilot.
4. Put the OSRM HTTP service behind a TLS reverse proxy that accepts only the project's secret bearer token. Do not expose an unauthenticated OSRM port to the internet.
5. Make the endpoint reachable from Supabase Edge Functions over HTTPS. A free tunnel can avoid buying a VPS, but the host computer must remain online; protect the tunnel with the bearer-token gate and firewall rules.
6. Set Supabase Edge Function secrets:
   - `ROUTING_SERVICE_URL`: HTTPS base URL of the private OSRM-compatible endpoint (no trailing route path required).
   - `ROUTING_SERVICE_TOKEN`: long random secret, identical to the reverse-proxy validation secret.
7. Test with synthetic coordinates only. Confirm the service returns OSRM Route API JSON, including `code: "Ok"` and `routes[0].distance` in meters.

## OSRM local build outline

Use the official OSRM Docker image and an extract file stored locally:

```bash
# Download an appropriate, small OSM extract first.
# Then, in the directory containing the .osm.pbf file:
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

The last command binds to loopback only. Do not change it to a public bind until a TLS reverse proxy and token authentication are in place. The proxy must forward `/route/v1/driving/{coordinates}?overview=false&steps=false` to the local OSRM server and reject requests without the configured bearer token.

## Current release gate

- No routing host, tunnel, token, or Supabase secret has been configured.
- The Edge Function has not been deployed.
- Do not create live delivery jobs or use real patient coordinates until the private endpoint has been independently tested and the function is deployed.
- OpenStreetMap attribution must be displayed wherever map data is presented: "© OpenStreetMap contributors".
- If the computer is off or the internet/tunnel is unavailable, courier route start must fail safely; do not substitute straight-line distance or a public demo route for billing.

## References

- OSRM backend and official Docker workflow: https://github.com/Project-OSRM/osrm-backend
- OpenStreetMap data attribution guidance: https://www.openstreetmap.org/copyright
