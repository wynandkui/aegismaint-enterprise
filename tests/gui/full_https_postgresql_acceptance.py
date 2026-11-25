#!/usr/bin/env python3
"""Isolated HTTPS Chrome -> Apache/PHP-FPM -> PostgreSQL 17 acceptance.

Requires Docker, OpenSSL, certutil, PHP CLI and Google Chrome. Creates and
DESTROYS a uniquely named Docker Compose project/volume. Never use production.
"""
import html
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
PROJECT = 'aegis_gui01_' + secrets.token_hex(4)
DB = 'aegis_gui01_synthetic'
ADMIN = 'gui01_owner'
ADMIN_PASSWORD = secrets.token_hex(24)
AUTH_PASSWORD = secrets.token_hex(24)
WORK_PASSWORD = secrets.token_hex(24)
MANAGER_PASSWORD = secrets.token_hex(16)
TECH_PASSWORD = secrets.token_hex(16)
OTHER_PASSWORD = secrets.token_hex(16)
KEY_NAME = 'gui01_synthetic_key'
SIGNING_SECRET = secrets.token_hex(32)
PORT = 18443

def run(cmd, *, input=None, env=None, timeout=120, capture=True):
    result = subprocess.run(cmd, input=input, text=True, cwd=ROOT, env=env,
                            capture_output=capture, timeout=timeout)
    if result.returncode:
        raise RuntimeError('Command failed: ' + ' '.join(cmd[:5]) + '\n' + result.stderr[-1400:])
    return result.stdout

def sql(statement, env):
    return run(['docker','exec','-i',PROJECT+'-postgres-1','psql','-X','-A','-t','-v','ON_ERROR_STOP=1',
                '-U',ADMIN,'-d',DB], input=statement, env=env)

def pw_hash(password):
    return run(['php','-r','echo password_hash(stream_get_contents(STDIN), PASSWORD_DEFAULT);'],input=password)

def main(tmp):
    t = Path(tmp)
    cert, key = t/'cert.pem', t/'key.pem'
    run(['openssl','req','-x509','-newkey','rsa:2048','-nodes','-days','1',
         '-subj','/CN=localhost','-addext','subjectAltName=DNS:localhost',
         '-keyout',str(key),'-out',str(cert)])
    config = t/'aegismaint.conf'
    config.write_text((ROOT/'docker/apache/aegismaint.conf').read_text() + '''\nListen 443\n<VirtualHost *:443>\n  ServerName localhost\n  SSLEngine on\n  SSLCertificateFile /usr/local/apache2/conf/gui01/cert.pem\n  SSLCertificateKeyFile /usr/local/apache2/conf/gui01/key.pem\n  DocumentRoot /usr/local/apache2/htdocs\n</VirtualHost>\n''')
    public_copy = t/'public'
    shutil.copytree(ROOT/'public', public_copy)
    override = t/'override.yml'
    override.write_text('''services:
  apache:
    ports:
      - "127.0.0.1:18443:443"
    volumes:
      - "'''+str(config)+''':/usr/local/apache2/conf/extra/aegismaint.conf:ro"
      - "'''+str(cert)+''':/usr/local/apache2/conf/gui01/cert.pem:ro"
      - "'''+str(key)+''':/usr/local/apache2/conf/gui01/key.pem:ro"
      - "'''+str(public_copy)+''':/usr/local/apache2/htdocs:ro"
  app:
    environment:
      AEGISMAINT_ALLOWED_HOSTS: localhost:18443
      AEGISMAINT_AUTH_DSN: pgsql:host=postgres;port=5432;dbname=aegis_gui01_synthetic
      AEGISMAINT_AUTH_DB_USER: gui01_auth
      AEGISMAINT_AUTH_DB_PASSWORD: '''+AUTH_PASSWORD+'''
      AEGISMAINT_VS01_DB_USER: gui01_workflow
      AEGISMAINT_VS01_DB_PASSWORD: '''+WORK_PASSWORD+'''
      AEGISMAINT_VS01_WRITE_ENABLED: "1"
      AEGISMAINT_AUDIT_SIGNING_KEY_NAME: '''+KEY_NAME+'''
      AEGISMAINT_AUDIT_SIGNING_SECRET: '''+SIGNING_SECRET+'''
''')
    env = dict(os.environ, APP_PORT='127.0.0.1:18088', DB_NAME=DB, DB_USER=ADMIN,
               DB_PASSWORD=ADMIN_PASSWORD)
    compose = ['docker','compose','-f','compose.yaml','-f',str(override),'-p',PROJECT]
    try:
        print('GUI-01: building isolated Apache/PHP/PostgreSQL stack',flush=True)
        run(compose+['up','-d','--build'],env=env,timeout=220)
        migrations = sorted((ROOT/'database/migrations').glob('[0-9][0-9][0-9][0-9]_*.sql'))
        for migration in migrations:
            sql(migration.read_text(),env)
        print(f'PASS: {len(migrations)} PostgreSQL migrations applied to isolated database',flush=True)
        fixture = '''BEGIN;
SET session_replication_role='replica';
INSERT INTO tenants(code,name) VALUES ('GUI01-A','Synthetic A'),('GUI01-B','Synthetic B');
INSERT INTO properties(tenant_id,code,name) VALUES(1,'P1','Property 1'),(2,'P2','Property 2');
INSERT INTO employee_accounts(login_name,password_hash) VALUES
 ('gui01_manager','''+"'"+pw_hash(MANAGER_PASSWORD)+"'"+'''),
 ('gui01_tech','''+"'"+pw_hash(TECH_PASSWORD)+"'"+'''),
 ('gui01_other','''+"'"+pw_hash(OTHER_PASSWORD)+"'"+''');
INSERT INTO employee_tenant_memberships(employee_id,tenant_id,role_name) VALUES
 (1,1,'manager'),(2,1,'technician'),(3,2,'manager');
INSERT INTO employee_property_assignments(employee_id,tenant_id,property_id) VALUES
 (1,1,1),(2,1,1),(3,2,2);
INSERT INTO locations(tenant_id,property_id,code,name,location_type) VALUES
 (1,1,'L1','Synthetic room','room'),(2,2,'L2','Synthetic room','room');
INSERT INTO asset_categories(tenant_id,code,name) VALUES(1,'C1','Category 1'),(2,'C2','Category 2');
INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES
 (1,1,1,1,'A1','Synthetic pump','active'),(2,2,2,2,'A2','Synthetic motor','active');
INSERT INTO audit_signing_keys(key_name,secret) VALUES('''+"'"+KEY_NAME+"',decode('"+SIGNING_SECRET.encode().hex()+"','hex'))"+''';
SET session_replication_role='origin';
COMMIT;
'''
        sql(fixture,env)
        grants = '''CREATE ROLE gui01_auth LOGIN PASSWORD '''+"'"+AUTH_PASSWORD+"'"+''' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT aegismaint_auth_runtime TO gui01_auth;
CREATE ROLE gui01_workflow LOGIN PASSWORD '''+"'"+WORK_PASSWORD+"'"+''' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT CONNECT ON DATABASE aegis_gui01_synthetic TO gui01_auth,gui01_workflow;
GRANT USAGE ON SCHEMA public TO gui01_workflow;
GRANT SELECT ON employee_accounts,employee_tenant_memberships,employee_property_assignments,
 properties,assets,work_requests,work_orders,work_order_assignments TO gui01_workflow;
GRANT EXECUTE ON FUNCTION public.fn_verify_employee_session(text,text,integer) TO gui01_workflow;
GRANT INSERT ON work_requests,work_orders,work_order_assignments TO gui01_workflow;
GRANT UPDATE(work_order_id) ON work_requests TO gui01_workflow;
GRANT UPDATE(status) ON work_orders TO gui01_workflow;
GRANT USAGE ON SEQUENCE work_requests_id_seq,work_orders_id_seq,work_order_assignments_id_seq TO gui01_workflow;
GRANT EXECUTE ON FUNCTION fn_vs01_property_permission(bigint,bigint,bigint,text) TO gui01_workflow;
GRANT EXECUTE ON FUNCTION fn_vs01_transition_allowed(text,text) TO gui01_workflow;
'''
        sql(grants,env)
        assert sql("SELECT rolsuper::text FROM pg_roles WHERE rolname='gui01_workflow';",env).strip() in ('f','false')
        assert sql("SELECT has_table_privilege('gui01_workflow','public.employee_sessions','SELECT')::text || ':' || has_column_privilege('gui01_workflow','public.employee_sessions','last_seen_at','UPDATE')::text || ':' || has_function_privilege('gui01_workflow','public.fn_verify_employee_session(text,text,integer)','EXECUTE')::text;",env).strip() == 'false:false:true'
        print('PASS: isolated manager/technician/other fixtures and distinct non-superuser auth/workflow logins',flush=True)
        # The page exercises real browser fetches, secure cookies and the actual PHP router.
        script = r'''<!doctype html><meta charset="utf-8"><title>GUI01 real browser acceptance</title><pre id="result">RUNNING</pre><script>
(async()=>{
 const passed=[]; const expect=(ok,label)=>{if(!ok)throw Error(label);passed.push(label)};
 const auth=async(user,password)=>{let r=await fetch('/auth/login',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({login:user,password})});let data=await r.json();expect(r.status===200 && /^[a-f0-9]{64}$/.test(data.csrf_token||''),'real browser login '+user);return data.csrf_token};
 const write=async(path,body,csrf)=>{let r=await fetch(path,{method:'POST',headers:{'Content-Type':'application/json','X-CSRF-Token':csrf,'X-Request-Id':'gui01_'+crypto.randomUUID().replaceAll('-','')},body:JSON.stringify({tenant_id:1,property_id:1,...body})});return [r.status,await r.json()]};
 const ok=async(path,body,csrf)=>{let [status,json]=await write(path,body,csrf);expect(status===200,'HTTP 200 '+path+' '+JSON.stringify(body));return json.data};
 const denied=async(path,body,csrf,label)=>{let [status]=await write(path,body,csrf);expect(status===403,label)};
 const scope={tenant_id:1,property_id:1};
 let session=await fetch('/auth/session');expect(session.status===401,'anonymous session HTTP 401');
 const doc=document;
 const wait=async(fn,label)=>{for(let i=0;i<80;i++){if(fn())return;await new Promise(r=>setTimeout(r,50))}throw Error('GUI timeout: '+label)};
 await wait(()=>doc.getElementById('session-status').textContent==='Not signed in','initial GUI session');
 expect([...doc.querySelectorAll('.workflow-submit')].every(x=>x.disabled),'GUI workflow locked before login');
 doc.getElementById('login-name').value='gui01_manager';doc.getElementById('login-password').value=MANAGER_PASS;
 doc.getElementById('login-form').dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
 await wait(()=>doc.getElementById('session-status').textContent.includes('Signed in'),'GUI login form');
 expect([...doc.querySelectorAll('.workflow-submit')].every(x=>!x.disabled),'GUI workflow unlocked after real login');
 doc.querySelector('.scope-tenant').value='1';doc.querySelector('.scope-property').value='1';
 const guiSubmit=async(formId,fields)=>{
   const form=doc.getElementById(formId);
   for(const [name,value] of Object.entries(fields)){
     const control=form.elements.namedItem(name);control.value=String(value);
     if(name==='expected_status')control.dispatchEvent(new Event('change'));
   }
   form.dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
   await wait(()=>{
     const state=doc.getElementById('workflow-status').textContent;
     if (/^Operation rejected or unavailable/.test(state)) {
       throw Error('GUI '+formId+' rejected: '+(state.match(/HTTP [0-9]{3}/)?.[0] || 'unknown status'));
     }
     if (state.startsWith('Operation result could not be verified')) throw Error('GUI '+formId+' result unverified');
     return state.startsWith('Operation accepted');
   },'GUI '+formId);
   return doc.getElementById('workflow-status').textContent;
 };
 const guiRequest=await guiSubmit('request-form',{asset_id:1,title:'Real GUI form request'});
 const guiRequestId=Number(guiRequest.match(/Record ID (\d+)/)?.[1]);expect(guiRequestId>0,'GUI work-request form persisted');
 const guiOrder=await guiSubmit('order-form',{request_id:guiRequestId,number:'GUI01-FORM-001',title:'Real GUI form order'});
 const guiOrderId=Number(guiOrder.match(/Record ID (\d+)/)?.[1]);expect(guiOrderId>0,'GUI work-order form persisted');
 await guiSubmit('transition-form',{work_order_id:guiOrderId,expected_status:'draft',next_status:'submitted'});
 await guiSubmit('transition-form',{work_order_id:guiOrderId,expected_status:'submitted',next_status:'approved'});
 await guiSubmit('assignment-form',{work_order_id:guiOrderId,employee_id:2});
 expect(true,'GUI assignment form accepted by PostgreSQL');
 const manager=await auth('gui01_manager',MANAGER_PASS);
 session=await fetch('/auth/session');expect(session.status===200 && (await session.json()).employee_id===1,'secure browser session cookie');
 let request=await ok('/api/work-requests',{asset_id:1,title:'Synthetic GUI pump request'},manager);
 let order=await ok('/api/work-orders/create',{request_id:request.id,number:'GUI01-001',title:'Synthetic GUI pump order'},manager);
 await denied('/api/work-orders/transition',{work_order_id:order.id,expected_status:'draft',next_status:'closed'},manager,'invalid lifecycle edge denied');
 await ok('/api/work-orders/transition',{work_order_id:order.id,expected_status:'draft',next_status:'submitted'},manager);
 await ok('/api/work-orders/transition',{work_order_id:order.id,expected_status:'submitted',next_status:'approved'},manager);
 await ok('/api/work-orders/assign',{work_order_id:order.id,employee_id:2},manager);
 await ok('/api/work-orders/transition',{work_order_id:order.id,expected_status:'approved',next_status:'assigned'},manager);
 await denied('/api/work-requests',{asset_id:2,title:'Cross tenant',tenant_id:2,property_id:2},manager,'manager cross-tenant write denied');
 await denied('/api/work-requests',{asset_id:1,title:'Wrong CSRF'},'0'.repeat(64),'CSRF denial');
 const tech=await auth('gui01_tech',TECH_PASS);
 await denied('/api/work-orders/transition',{work_order_id:order.id,expected_status:'assigned',next_status:'cancelled'},tech,'technician cannot cancel');
 await ok('/api/work-orders/transition',{work_order_id:order.id,expected_status:'assigned',next_status:'in_progress'},tech);
 await ok('/api/work-orders/transition',{work_order_id:order.id,expected_status:'in_progress',next_status:'completed'},tech);
 await denied('/api/work-orders/transition',{work_order_id:order.id,expected_status:'completed',next_status:'verified'},tech,'technician cannot verify');
 const other=await auth('gui01_other',OTHER_PASS);
 await denied('/api/work-orders/transition',{work_order_id:order.id,expected_status:'completed',next_status:'verified'},other,'other tenant cannot verify');
 const manager2=await auth('gui01_manager',MANAGER_PASS);
 await ok('/api/work-orders/transition',{work_order_id:order.id,expected_status:'completed',next_status:'verified'},manager2);
 await ok('/api/work-orders/transition',{work_order_id:order.id,expected_status:'verified',next_status:'closed'},manager2);
 const logout=await fetch('/auth/logout',{method:'POST',headers:{'Content-Type':'application/json','X-CSRF-Token':manager2},body:'{}'});
 expect(logout.status===200,'real browser logout');
 session=await fetch('/auth/session');expect(session.status===401,'revoked session denied');
 document.getElementById('result').textContent='GUI01_PASS '+JSON.stringify({checks:passed.length,request_id:request.id,work_order_id:order.id,details:passed});
})().catch(e=>document.getElementById('result').textContent='GUI01_FAIL '+e.message);
</script>'''
        script=script.replace('MANAGER_PASS',json.dumps(MANAGER_PASSWORD)).replace('TECH_PASS',json.dumps(TECH_PASSWORD)).replace('OTHER_PASS',json.dumps(OTHER_PASSWORD))
        js = script.split('<script>', 1)[1].split('</script>', 1)[0]
        original = (ROOT/'public/app.html').read_text()
        (public_copy/'gui01-browser.html').write_text(original.replace('</body>',
            '<pre id=\"result\">RUNNING</pre><script>window.addEventListener(\"load\",()=>{' + js + '});</script></body>'))
        (public_copy/'gui01-browser.html').chmod(0o644)
        public_copy.chmod(0o755)
        chrome_home=t/'home'; nss=chrome_home/'.pki/nssdb'; nss.mkdir(parents=True)
        run(['certutil','-N','-d','sql:'+str(nss),'--empty-password'])
        run(['certutil','-A','-d','sql:'+str(nss),'-n','GUI01 disposable localhost CA','-t','C,,','-i',str(cert)])
        chrome_env=dict(env,HOME=str(chrome_home))
        output=run(['google-chrome','--headless','--no-sandbox','--disable-gpu',
                    '--disable-dev-shm-usage','--disable-background-networking',
                    '--virtual-time-budget=12000','--user-data-dir='+str(t/'chrome-profile'),
                    '--dump-dom','https://localhost:'+str(PORT)+'/gui01-browser.html'],
                   env=chrome_env,timeout=50)
        result=re.search(r'<pre id="result">(.*?)</pre>',output,re.S)
        message=html.unescape(result.group(1)) if result else output[-1200:]
        if not message.startswith('GUI01_PASS '):
            raise RuntimeError('Browser acceptance failed: '+message[:1500])
        data=json.loads(message[len('GUI01_PASS '):]); print('PASS: trusted localhost HTTPS Chrome browser -> real auth/workflow PostgreSQL, '+str(data['checks'])+' assertions',flush=True)
        result=sql("SELECT status,(SELECT count(*) FROM work_order_status_history WHERE work_order_id="+str(data['work_order_id'])+") FROM work_orders WHERE id="+str(data['work_order_id'])+";",env)
        if 'closed|7' not in result:
            raise RuntimeError('Database final state/history mismatch: '+result)
        print('PASS: PostgreSQL final closed state, seven immutable status-history events',flush=True)
    finally:
        run(compose+['down','-v','--remove-orphans'],env=env,timeout=100)
        print('PASS: isolated Docker stack and database volume removed',flush=True)

if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='aegis-gui01-full-') as directory:
        main(directory)
