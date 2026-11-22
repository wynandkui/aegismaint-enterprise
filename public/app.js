'use strict';
(() => {
  const views = ['dashboard','assets','workorders','maintenance','security'];
  const titles = {dashboard:'Operations overview',assets:'Asset register',workorders:'Work-order management',maintenance:'Preventive maintenance',security:'Security & access'};
  const status = document.getElementById('session-status');
  const message = document.getElementById('security-message');
  let csrf = null;
  const secure = window.location.protocol === 'https:';
  const show = (name) => {
    if (!views.includes(name)) return;
    for (const v of views) document.getElementById('view-' + v).classList.toggle('hidden',v !== name);
    document.getElementById('heading').textContent = titles[name];
    for (const button of document.querySelectorAll('[data-view]')) {
      const active = button.dataset.view === name;
      button.classList.toggle('active',active);
      if (active) button.setAttribute('aria-current','page'); else button.removeAttribute('aria-current');
    }
  };
  document.querySelectorAll('[data-view]').forEach(b => b.addEventListener('click',() => show(b.dataset.view)));
  async function checkSession() {
    if (!secure) {
      status.textContent = 'HTTPS required';
      message.textContent = 'Authentication is disabled on HTTP. Use a trusted HTTPS deployment; do not enter credentials here.';
      document.getElementById('login-panel').classList.add('hidden');
      return;
    }
    try {
      const response = await fetch('/auth/session',{credentials:'same-origin',cache:'no-store'});
      if (response.ok) {
        const data = await response.json();
        status.textContent = 'Signed in · Employee ' + String(data.employee_id);
        message.textContent = 'Employee session verified. Operational data APIs are not yet connected.';
        document.getElementById('login-panel').classList.add('hidden');
        document.getElementById('logout-panel').classList.remove('hidden');
      } else if (response.status === 401) {
        csrf = null;
        status.textContent = 'Not signed in';
        message.textContent = 'No active employee session.';
        document.getElementById('login-panel').classList.remove('hidden');
        document.getElementById('logout-panel').classList.add('hidden');
      } else {
        status.textContent = 'Authentication unavailable';
        message.textContent = 'Authentication service returned status ' + response.status + '. Sign-in is unavailable.';
        document.getElementById('login-panel').classList.add('hidden');
      }
    } catch (_) {
      status.textContent = 'Authentication unavailable';
      message.textContent = 'Cannot reach the employee authentication service.';
      document.getElementById('login-panel').classList.add('hidden');
    }
  }
  document.getElementById('refresh-session').addEventListener('click',checkSession);
  document.getElementById('login-form').addEventListener('submit',async (event) => {
    event.preventDefault();
    if (!secure) return;
    const passwordInput = document.getElementById('login-password');
    const login = document.getElementById('login-name').value;
    const password = passwordInput.value;
    passwordInput.value = '';
    try {
      const response = await fetch('/auth/login',{method:'POST',credentials:'same-origin',headers:{'Content-Type':'application/json'},body:JSON.stringify({login,password}),cache:'no-store'});
      if (!response.ok) {message.textContent='Sign-in rejected or authentication unavailable ('+response.status+').';return;}
      const data = await response.json();
      csrf = typeof data.csrf_token === 'string' ? data.csrf_token : null;
      document.getElementById('logout-button').disabled = !csrf;
      await checkSession();
    } catch (_) {message.textContent='Authentication service unavailable.';}
  });
  document.getElementById('logout-button').addEventListener('click',async () => {
    if (!secure || !csrf) return;
    try {
      const response = await fetch('/auth/logout',{method:'POST',credentials:'same-origin',headers:{'Content-Type':'application/json','X-CSRF-Token':csrf},body:'{}',cache:'no-store'});
      if (response.ok) {csrf=null;document.getElementById('logout-button').disabled=true;await checkSession();}
      else message.textContent='Logout failed ('+response.status+').';
    } catch (_) {message.textContent='Logout service unavailable.';}
  });
  async function loadOperations(resource, targetId) {
    const target = document.getElementById(targetId);
    const tenant = document.querySelector('.scope-tenant').value;
    const property = document.querySelector('.scope-property').value;
    if (!secure || !/^[1-9][0-9]*$/.test(tenant) || !/^[1-9][0-9]*$/.test(property)) {
      target.textContent = 'HTTPS and positive tenant/property IDs are required.';
      return;
    }
    target.textContent = 'Requesting authorized records…';
    try {
      const url = '/api/' + resource + '?tenant_id=' + encodeURIComponent(tenant) + '&property_id=' + encodeURIComponent(property);
      const response = await fetch(url,{credentials:'same-origin',cache:'no-store'});
      if (!response.ok) {target.textContent = 'Records unavailable or access denied ('+response.status+').';return;}
      const payload = await response.json();
      if (!Array.isArray(payload.data)) throw new Error('Unexpected response');
      target.replaceChildren();
      if (payload.data.length === 0) {target.textContent='No authorized records in this property.';return;}
      const list = document.createElement('ul');
      for (const record of payload.data) {
        const li = document.createElement('li');
        li.textContent = resource === 'assets'
          ? String(record.asset_code) + ' · ' + String(record.name) + ' · ' + String(record.status)
          : String(record.number) + ' · ' + String(record.title) + ' · ' + String(record.status);
        list.append(li);
      }
      target.append(list);
    } catch (_) {target.textContent = 'Records unavailable; please retry.';}
  }
  document.getElementById('load-assets').addEventListener('click',() => loadOperations('assets','assets-result'));
  document.getElementById('load-workorders').addEventListener('click',() => loadOperations('work-orders','workorders-result'));
  checkSession();
})();