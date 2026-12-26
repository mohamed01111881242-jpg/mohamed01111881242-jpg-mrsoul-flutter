import { cpSync, mkdirSync, rmSync, writeFileSync, readFileSync } from "node:fs";
import { resolve } from "node:path";

const root = process.cwd();
const role = process.argv[2] || process.env.MAWEDAK_ROLE || "patient";
const roles = JSON.parse(readFileSync(resolve(root, "mobile/roles.json"), "utf8"));
const config = roles[role];
if (!config) {
  throw new Error(`Unknown Mawaedak app role "${role}". Choose: ${Object.keys(roles).join(", ")}`);
}

const source = resolve(root, "prototype");
const webRoot = resolve(root, "www");
const destination = resolve(webRoot, "prototype");

rmSync(webRoot, { recursive: true, force: true });
mkdirSync(webRoot, { recursive: true });
cpSync(source, destination, { recursive: true });

writeFileSync(resolve(webRoot, "index.html"), `<!doctype html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <meta name="theme-color" content="#123247">
  <meta name="mobile-web-app-capable" content="yes">
  <title>${config.appName}</title>
  <script>location.replace("/${config.entry}");</script>
</head>
<body><a href="/${config.entry}">فتح ${config.appName}</a></body>
</html>
`, "utf8");

writeFileSync(resolve(root, "capacitor.config.json"), JSON.stringify({
  appId: config.appId,
  appName: config.appName,
  webDir: "www",
  server: { androidScheme: "https" },
  android: { allowMixedContent: false }
}, null, 2) + "\n", "utf8");

console.log(`Prepared ${role} Android app: ${config.appId} -> /${config.entry}`);
