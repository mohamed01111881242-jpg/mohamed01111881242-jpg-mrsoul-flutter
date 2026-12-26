import { cpSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";

const root = process.cwd();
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
  <title>موعدك فارما</title>
  <script>location.replace("/prototype/index.html");</script>
</head>
<body><a href="/prototype/index.html">فتح موعدك فارما</a></body>
</html>
`, "utf8");

console.log("Prepared the local Capacitor web bundle in www/.");
