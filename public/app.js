'use strict';
(() => {
  const views = ['dashboard','assets','workorders','maintenance','security'];
  const titles = {dashboard:'Operations overview',assets:'Asset register',workorders:'Work-order management',maintenance:'Preventive maintenance',security:'Security & access'};
  const status = document.getElementById('session-status');
  const message = document.getElementById('security-message');
  let csrf = null;
  let authenticated = false;
  let busy = false;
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
      authenticated = false;
      updateWorkflowControls();
      status.textContent = 'HTTPS required';
      message.textContent = 'Authentication is disabled on HTTP. Use a trusted HTTPS deployment; do not enter credentials here.';
      document.getElementById('login-panel').classList.add('hidden');
      return;
    }
    try {
      const response = await fetch('/auth/session',{credentials:'same-origin',cache:'no-store'});
      if (response.ok) {
        const data = await response.json();
        authenticated = true;
        updateWorkflowControls();
        status.textContent = 'Signed in · Employee ' + String(data.employee_id);
        message.textContent = 'Employee session verified. Workflow operations require an active CSRF token and server authorization.';
        document.getElementById('login-panel').classList.add('hidden');
        document.getElementById('logout-panel').classList.remove('hidden');
      } else if (response.status === 401) {
        csrf = null;
        authenticated = false;
        updateWorkflowControls();
        status.textContent = 'Not signed in';
        message.textContent = 'No active employee session.';
        document.getElementById('login-panel').classList.remove('hidden');
        document.getElementById('logout-panel').classList.add('hidden');
      } else {
        authenticated = false;
        updateWorkflowControls();
        status.textContent = 'Authentication unavailable';
        message.textContent = 'Authentication service returned status ' + response.status + '. Sign-in is unavailable.';
        document.getElementById('login-panel').classList.add('hidden');
      }
    } catch (_) {
      authenticated = false;
      updateWorkflowControls();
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
      if (!response.ok) {csrf=null;authenticated=false;updateWorkflowControls();message.textContent='Sign-in rejected or authentication unavailable ('+response.status+').';return;}
      const data = await response.json();
      csrf = typeof data.csrf_token === 'string' && /^[a-f0-9]{64}$/.test(data.csrf_token) ? data.csrf_token : null;
      updateWorkflowControls();
      document.getElementById('logout-button').disabled = !csrf;
      await checkSession();
    } catch (_) {message.textContent='Authentication service unavailable.';}
  });
  document.getElementById('logout-button').addEventListener('click',async () => {
    if (!secure || !csrf) return;
    try {
      const response = await fetch('/auth/logout',{method:'POST',credentials:'same-origin',headers:{'Content-Type':'application/json','X-CSRF-Token':csrf},body:'{}',cache:'no-store'});
      if (response.ok) {csrf=null;authenticated=false;updateWorkflowControls();document.getElementById('logout-button').disabled=true;await checkSession();}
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
  const transitions = {
    draft:['submitted','cancelled'],submitted:['approved','rejected','cancelled'],
    approved:['assigned','cancelled'],assigned:['in_progress','on_hold','cancelled'],
    in_progress:['on_hold','completed','cancelled'],on_hold:['in_progress','cancelled'],
    completed:['verified','reopened'],verified:['closed','reopened'],
    reopened:['assigned','cancelled'],closed:[],rejected:[],cancelled:[]
  };
  const workflowStatus = document.getElementById('workflow-status');
  const expectedStatus = document.querySelector('#transition-form [name="expected_status"]');
  const nextStatus = document.querySelector('#transition-form [name="next_status"]');
  function addStatus(select, value) {
    const option = document.createElement('option');
    option.value = value;
    option.textContent = value.replaceAll('_',' ');
    select.append(option);
  }
  Object.keys(transitions).forEach(value => addStatus(expectedStatus,value));
  expectedStatus.addEventListener('change',() => {
    nextStatus.replaceChildren();
    addStatus(nextStatus,'');
    transitions[expectedStatus.value]?.forEach(value => addStatus(nextStatus,value));
  });
  function updateWorkflowControls() {
    const ready = secure && authenticated && /^[a-f0-9]{64}$/.test(csrf || '') && !busy;
    document.querySelectorAll('.workflow-submit').forEach(button => {button.disabled = !ready;});
    if (!ready && !busy) workflowStatus.textContent = 'Workflow locked: HTTPS sign-in and a fresh CSRF token are required. Sign in again after reloading the page.';
  }
  function scope() {
    const tenant = document.querySelector('.scope-tenant').value.trim();
    const property = document.querySelector('.scope-property').value.trim();
    if (!/^[1-9][0-9]*$/.test(tenant) || !/^[1-9][0-9]*$/.test(property)) {
      throw new Error('Enter positive tenant and property IDs in the Asset register.');
    }
    return {tenant_id:Number(tenant),property_id:Number(property)};
  }
  const routes = {
    'request-form':'/api/work-requests',
    'order-form':'/api/work-orders/create',
    'assignment-form':'/api/work-orders/assign',
    'transition-form':'/api/work-orders/transition'
  };
  for (const [formId, route] of Object.entries(routes)) {
    const form = document.getElementById(formId);
    form.addEventListener('submit',async event => {
      event.preventDefault();
      if (!secure || !authenticated || !/^[a-f0-9]{64}$/.test(csrf || '') || busy) return;
      let payload;
      try {
        payload = {...scope(),...Object.fromEntries(new FormData(form).entries())};
        for (const key of ['asset_id','request_id','work_order_id','employee_id']) {
          if (key in payload) {
            if (!/^[1-9][0-9]*$/.test(String(payload[key]))) throw new Error('Invalid numeric ID.');
            payload[key] = Number(payload[key]);
          }
        }
        if (formId === 'transition-form' && !transitions[payload.expected_status]?.includes(payload.next_status)) {
          throw new Error('Select an allowed transition.');
        }
      } catch (error) {workflowStatus.textContent = error.message;return;}
      busy = true;
      updateWorkflowControls();
      workflowStatus.textContent = 'Submitting authorized operation…';
      try {
        const requestId = 'vs02_' + crypto.randomUUID().replaceAll('-','');
        const response = await fetch(route,{
          method:'POST',credentials:'same-origin',cache:'no-store',
          headers:{'Content-Type':'application/json','X-CSRF-Token':csrf,'X-Request-Id':requestId},
          body:JSON.stringify(payload)
        });
        if (!response.ok) {
          workflowStatus.textContent = 'Operation rejected or unavailable (HTTP ' + response.status + '). No success is assumed.';
          return;
        }
        const result = await response.json();
        if (!result || !result.data || (typeof result.data.id !== 'number' && result.data.accepted !== true)) {
          throw new Error('Unexpected server response');
        }
        workflowStatus.textContent = 'Operation accepted' + (result.data.id ? ' · Record ID ' + result.data.id : '') + '. Reload authorized records to confirm.';
        form.reset();
        if (formId === 'transition-form') expectedStatus.dispatchEvent(new Event('change'));
      } catch (_) {workflowStatus.textContent = 'Operation result could not be verified. Check authorized records before retrying.';}
      finally {busy = false;updateWorkflowControls();}
    });
  }
  updateWorkflowControls();
  checkSession();
})();