import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

const media = readFileSync('prototype/shared/media-notifications.js', 'utf8');
const push = readFileSync('prototype/shared/notification-push.js', 'utf8');
const worker = readFileSync('prototype/notification-sw.js', 'utf8');

test('in-app notification inbox is explicitly scoped to the signed-in profile', () => {
  const start = media.indexOf('async function loadNotifications()');
  const end = media.indexOf('\n  async function openPanel()', start);
  assert.notEqual(start, -1, 'loadNotifications must exist');
  assert.notEqual(end, -1, 'loadNotifications must have a bounded function body');
  const body = media.slice(start, end);
  assert.match(body, /from\("notifications"\)[\s\S]*?\.eq\("recipient_profile_id",\s*profile\.id\)/,
    'notification reads must filter by recipient_profile_id');
});

test('mark-as-read updates are scoped by both notification and recipient profile', () => {
  const start = media.indexOf('async function loadNotifications()');
  const end = media.indexOf('\n  async function openPanel()', start);
  const body = media.slice(start, end);
  assert.match(body, /\.update\(\{\s*read_at:[\s\S]*?\.eq\("id",\s*item\.id\)\.eq\("recipient_profile_id",\s*profile\.id\)/,
    'read updates must include both row id and current recipient profile');
});

test('browser push fetches public configuration before asking for notification permission', () => {
  const start = push.indexOf('button.addEventListener("click", async () => {');
  const end = push.indexOf('\n    });', start);
  assert.notEqual(start, -1, 'explicit opt-in click handler must exist');
  assert.notEqual(end, -1, 'explicit opt-in click handler must close');
  const body = push.slice(start, end);
  const configIndex = body.indexOf('await loadPublicKey()');
  const permissionIndex = body.indexOf('Notification.requestPermission()');
  assert.ok(configIndex >= 0 && permissionIndex > configIndex,
    'configuration must load before the permission prompt');
  assert.match(push, /functions\/v1\/get-web-push-config/);
  assert.doesNotMatch(push, /VAPID_PRIVATE_KEY|privateKey/i,
    'private VAPID material must never be embedded in browser code');
});

test('service worker displays generic push content and opens only the app route', () => {
  assert.match(worker, /لديك إشعار جديد/);
  assert.match(worker, /data:\s*\{\s*url:\s*"\/prototype\/"\s*\}/);
  assert.match(worker, /new URL\(event\.notification\.data\?\.url\s*\|\|\s*"\/prototype\/",\s*self\.location\.origin\)/);
});
