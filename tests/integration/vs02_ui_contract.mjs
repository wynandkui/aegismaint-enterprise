import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const html = readFileSync('public/app.html','utf8');
const js = readFileSync('public/app.js','utf8');
const css = readFileSync('public/app.css','utf8');
const controller = readFileSync('src/Http/WorkOrderController.php','utf8');
for (const form of ['request-form','order-form','assignment-form','transition-form']) {
  assert.match(html,new RegExp('id="'+form+'"'));
  assert.match(js,new RegExp("'"+form+"'"));
}
for (const endpoint of ['/api/work-requests','/api/work-orders/create','/api/work-orders/assign','/api/work-orders/transition']) {
  assert.ok(js.includes(endpoint));
}
assert.equal((html.match(/class="primary workflow-submit" type="submit" disabled/g)||[]).length,4);
assert.match(js,/credentials:'same-origin'/);
assert.match(js,/X-CSRF-Token/);
assert.match(js,/X-Request-Id/);
assert.match(js,/secure && authenticated &&/);
assert.match(js,/response\.ok/);
assert.match(js,/textContent = 'Operation rejected or unavailable/);
assert.match(js,/textContent = 'Operation result could not be verified/);
assert.match(js,/\.textContent =/);
assert.ok(!js.includes('innerHTML'));
assert.match(controller,/HTTP_ORIGIN/);
assert.match(controller,/application\/json/);
assert.match(css,/workflow-submit:disabled/);
console.log('PASS: VS-02 UI forms, routes, locked defaults, CSRF, origin, safe rendering and denial contract');
