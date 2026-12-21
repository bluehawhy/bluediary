import os
import re
import hmac
import hashlib
import time
import secrets
import ssl
import smtplib
from email.message import EmailMessage

import psycopg
from psycopg.types.json import Jsonb
from flask import Flask, request, abort, jsonify
from werkzeug.exceptions import HTTPException

app = Flask(__name__)
app.config['MAX_CONTENT_LENGTH'] = 25 * 1024 * 1024
ORIGIN = 'https://app.bluewaikiki.top'
MAIL_KEY = os.getenv('AUTH_SMTP_PASSWORD') or os.getenv('RESEND_API_KEY')
SENDER = os.getenv('AUTH_EMAIL_FROM', '블루다이어리 <no-reply@bluewaikiki.top>')


def connect():
    return psycopg.connect(os.environ['DATABASE_URL'], connect_timeout=5)


with connect() as db:
    db.execute("""
    CREATE TABLE IF NOT EXISTS bd_codes (
        email text PRIMARY KEY, digest text NOT NULL, attempts int NOT NULL DEFAULT 0,
        issued timestamptz NOT NULL DEFAULT now()
    );
    ALTER TABLE bd_codes ADD COLUMN IF NOT EXISTS link_digest text;
    CREATE TABLE IF NOT EXISTS bd_sends (
        address text NOT NULL, source text NOT NULL, sent timestamptz NOT NULL DEFAULT now()
    );
    CREATE TABLE IF NOT EXISTS bd_sessions (
        token text PRIMARY KEY, email text NOT NULL, expires timestamptz NOT NULL
    );
    CREATE TABLE IF NOT EXISTS bd_accounts (email text PRIMARY KEY, revision bigint NOT NULL DEFAULT 0);
    CREATE TABLE IF NOT EXISTS bd_records (
        email text REFERENCES bd_accounts, id text NOT NULL,
        modified bigint NOT NULL, revision bigint NOT NULL, body jsonb,
        PRIMARY KEY(email,id)
    );
    CREATE INDEX IF NOT EXISTS bd_changes ON bd_records(email,revision);
    """)


@app.before_request
def check_origin():
    if request.headers.get('Origin') not in (None, ORIGIN):
        abort(403)
    if request.method == 'POST' and not request.is_json:
        abort(415)


@app.after_request
def headers(response):
    response.headers.update({
        'Cache-Control': 'no-store', 'Access-Control-Allow-Origin': ORIGIN,
        'Access-Control-Allow-Methods': 'POST,GET,OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type,Authorization',
        'Access-Control-Max-Age': '3600',
        'X-Content-Type-Options': 'nosniff',
    })
    return response


@app.errorhandler(HTTPException)
def http_error(error):
    return jsonify(error=error.code), error.code


@app.errorhandler(Exception)
def internal(error):
    app.logger.error('request failed: %s', type(error).__name__)
    return jsonify(error=500), 500


@app.get('/healthz')
def health():
    with connect() as db:
        db.execute('SELECT 1 FROM bd_accounts LIMIT 1')
    return jsonify(status='ok', email_ready=bool(MAIL_KEY))


def payload():
    data = request.get_json()
    if not isinstance(data, dict):
        abort(400)
    return data


def address():
    if not MAIL_KEY:
        abort(503)
    value = payload().get('email')
    if not isinstance(value, str) or len(value) > 254:
        abort(400)
    value = value.lower().strip()
    if not re.fullmatch(r"[a-z0-9._%+'-]{1,64}@[a-z0-9.-]+\.[a-z]{2,63}", value):
        abort(400)
    return value


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def otp_hash(email, code):
    return hmac.digest(MAIL_KEY.encode(), (email + ':' + code).encode(), 'sha256').hex()


def verification_message(email, code, link):
    msg = EmailMessage()
    msg['Subject'] = '블루다이어리 이메일 인증'
    msg['From'], msg['To'] = SENDER, email
    notice = ('본인이 요청한 경우에만 인증하세요. 다른 사람이 보낸 요청을 승인하면 '
              '그 기기에서 내 기록을 볼 수 있습니다. 링크와 번호는 공유하지 마세요.')
    caption = '인증을 요청한 브라우저에서 링크를 열면 원래 창에서 인증이 완료됩니다.'
    fallback = '다른 기기에서 메일을 읽고 있다면 원래 화면에 아래 번호를 입력하세요.'
    intro = f'{caption}\n{link}\n\n{fallback}\n' if link else ''
    msg.set_content(f'블루다이어리 이메일 인증\n\n{intro}인증번호  {code}\n'
                    f'10분 이내에 한 번만 사용할 수 있습니다.\n\n{notice}')
    button = f"""
        <p style="margin:12px 0 20px">{caption}</p>
        <a href="{link}" style="display:inline-block;padding:14px 28px;border-radius:12px;
           background:#1867cf;color:white;text-decoration:none;font-weight:700">이메일 인증하기</a>
        <p style="margin:28px 0 8px">{fallback}</p>""" if link else '<p>인증번호를 입력해 주세요.</p>'
    msg.add_alternative(f"""<!doctype html><html lang="ko"><body style="margin:0;background:#f2f7ff">
      <div style="max-width:460px;margin:24px auto;background:white;border:1px solid #d9e8ff;
           padding:30px;border-radius:18px;font:15px/1.7 sans-serif;color:#203552">
        <b style="color:#1867cf">🌴 블루다이어리</b>
        <h1 style="font-size:22px;margin:12px 0">이메일 인증</h1>
        {button}
        <div style="font:700 28px monospace;letter-spacing:5px;padding:12px 0">{code}</div>
        <p>10분 이내에 한 번만 사용할 수 있어요.</p>
        <p style="border-top:1px solid #e5ecf5;padding-top:16px;font-size:13px;color:#526581">{notice}</p>
      </div></body></html>""", subtype='html')
    return msg



@app.post('/auth/request')
def send():
    email = address()
    source = digest(request.remote_addr or 'local')
    code = f'{secrets.randbelow(1000000):06d}'
    signature = otp_hash(email, code)
    # The channel only identifies the waiting tab. The proof is sent solely by email.
    link_token = secrets.token_urlsafe(32) if payload().get('link') is True else None
    channel = secrets.token_urlsafe(24) if link_token else None
    link = f'{ORIGIN}/bluediary/verify.html#{channel}.{link_token}' if link_token else None
    with connect() as db:
        db.execute('LOCK TABLE bd_sends IN EXCLUSIVE MODE')
        db.execute("DELETE FROM bd_sends WHERE sent < now() - interval '1 hour'")
        db.execute("DELETE FROM bd_codes WHERE issued < now() - interval '10 minutes'")
        db.execute("DELETE FROM bd_sessions WHERE expires < now()")
        counts = db.execute("""
            SELECT count(*) FILTER (WHERE address=%s AND sent>now()-interval '60 seconds'),
                   count(*) FILTER (WHERE address=%s), count(*) FILTER (WHERE source=%s), count(*)
            FROM bd_sends
        """, (digest(email),digest(email),source)).fetchone()
        if any(n >= limit for n,limit in zip(counts,(1,6,60,100))):
            abort(429)
        db.execute('INSERT INTO bd_sends(address,source) VALUES (%s,%s)', (digest(email),source))
        db.execute("""INSERT INTO bd_codes(email,digest,link_digest) VALUES(%s,%s,%s)
            ON CONFLICT(email) DO UPDATE SET digest=excluded.digest,link_digest=excluded.link_digest,
                issued=now(),attempts=0""", (email,signature,digest(link_token) if link_token else None))
    msg = verification_message(email, code, link)
    try:
        with smtplib.SMTP_SSL('smtp.resend.com', 465, timeout=12, context=ssl.create_default_context()) as smtp:
            smtp.login('resend', MAIL_KEY.strip())
            smtp.send_message(msg)
    except (OSError, smtplib.SMTPException) as exc:
        app.logger.warning('mail delivery failed: %s', type(exc).__name__)
        with connect() as db:
            db.execute('DELETE FROM bd_codes WHERE email=%s AND digest=%s', (email,signature))
        abort(502)
    return jsonify(sent=True, channel=channel)


@app.post('/auth/verify')
def verify():
    email = address()
    data = payload()
    via_link = 'link_token' in data
    if via_link == ('code' in data):
        abort(400)
    proof = data['link_token' if via_link else 'code']
    pattern = r'[A-Za-z0-9_-]{43}' if via_link else r'[0-9]{6}'
    if not isinstance(proof, str) or not re.fullmatch(pattern, proof):
        abort(400)
    candidate = digest(proof) if via_link else otp_hash(email, proof)
    with connect() as db:
        # Both proofs share a single locked row, expiry and consumption point.
        row = db.execute("""SELECT digest,link_digest FROM bd_codes WHERE email=%s AND attempts<5
            AND issued>now()-interval '10 minutes' FOR UPDATE""", (email,)).fetchone()
        expected = row[1 if via_link else 0] if row else None
        if not expected or not hmac.compare_digest(expected,candidate):
            if row and not via_link:
                db.execute('UPDATE bd_codes SET attempts=attempts+1 WHERE email=%s', (email,))
            return jsonify(error=401), 401
        db.execute('DELETE FROM bd_codes WHERE email=%s', (email,))
        # Check existence only after authentication. A named but empty diary
        # is a valid backup, even when it contains no journal entries.
        if payload().get('restore_only') is True:
            profile = db.execute(
                "SELECT 1 FROM bd_records WHERE email=%s AND id='profile:name' AND body IS NOT NULL",
                (email,)
            ).fetchone()
            if not profile:
                return jsonify(error='diary_not_found'), 404
        else:
            db.execute('INSERT INTO bd_accounts(email) VALUES (%s) ON CONFLICT DO NOTHING', (email,))
        token = secrets.token_urlsafe(40)
        db.execute("INSERT INTO bd_sessions VALUES (%s,%s,now()+interval '90 days')", (digest(token),email))
    return jsonify(email=email,token=token)


def session(db):
    raw = request.headers.get('Authorization','')
    if not raw.startswith('Bearer '):
        abort(401)
    token = digest(raw[7:])
    row = db.execute('SELECT email FROM bd_sessions WHERE token=%s AND expires>now()', (token,)).fetchone()
    if not row:
        abort(401)
    return row[0],token


@app.post('/auth/logout')
def logout():
    with connect() as db:
        _,token = session(db)
        db.execute('DELETE FROM bd_sessions WHERE token=%s', (token,))
    return jsonify(done=True)


def validate(change):
    if not isinstance(change,dict):
        abort(400)
    key,stamp,value = change.get('id'),change.get('ts'),change.get('value')
    if not isinstance(key,str) or not re.fullmatch(
            r'(?:entries|channels|tasks):[\w-]{1,160}|(?:mood|weather|notes:(?:week|month)):\d{4}-\d\d-\d\d|profile:name|preferences:settings',key):
        abort(400)
    if type(stamp) is not int or not 0 <= stamp <= int(time.time()*1000)+300000 or 'value' not in change:
        abort(422)
    kind,identity = key.split(':',1)
    if value is None:
        if kind in ('channels','profile','preferences'):
            abort(400)
        return
    if kind in ('entries','channels','tasks'):
        if not isinstance(value,dict) or value.get('id') != identity:
            abort(400)
    if kind in ('notes','profile') and not isinstance(value,str):
        abort(400)
    if kind in ('mood','weather') and (type(value) is not int or not 0 <= value < (7 if kind=='mood' else 10)):
        abort(400)
    if kind=='preferences' and not isinstance(value,dict):
        abort(400)


@app.post('/sync')
def sync():
    data = payload()
    since,changes = data.get('since'),data.get('changes')
    if type(since) is not int or since<0 or not isinstance(changes,list) or len(changes)>256:
        abort(400)
    for change in changes:
        validate(change)
    with connect() as db:
        email,_ = session(db)
        # An account lock keeps revision order identical to commit order across devices.
        rev = db.execute('SELECT revision FROM bd_accounts WHERE email=%s FOR UPDATE',(email,)).fetchone()[0]
        if since>rev:
            abort(409)
        rejected = []
        for change in changes:
            key,ts,value = change['id'],change['ts'],change['value']
            updated = db.execute("""INSERT INTO bd_records(email,id,modified,revision,body) VALUES(%s,%s,%s,%s,%s)
                ON CONFLICT(email,id) DO UPDATE SET modified=excluded.modified,revision=excluded.revision,body=excluded.body
                WHERE bd_records.modified < excluded.modified RETURNING revision""",
                (email,key,ts,rev+1,Jsonb(value) if value is not None else None)).fetchone()
            if updated:
                rev += 1
            else:
                rejected.append(key)
        if changes:
            db.execute('UPDATE bd_accounts SET revision=%s WHERE email=%s',(rev,email))
        # Return the canonical version even for an older upload behind the cursor.
        rows = db.execute("""SELECT id,modified,body,revision FROM bd_records
            WHERE email=%s AND (revision>%s OR id=ANY(%s)) ORDER BY revision""",
            (email,since,rejected)).fetchall()
    return jsonify(cursor=rev,records=[dict(id=k,ts=t,value=v) for k,t,v,_ in rows])


# Support both prefix-preserving and prefix-stripping platform routers.
for rule in list(app.url_map.iter_rules()):
    if rule.endpoint!='static':
        app.add_url_rule('/bluediary'+rule.rule, 'public_'+rule.endpoint, app.view_functions[rule.endpoint],
                         # Keep Flask's automatic preflight instead of calling the POST handler.
                         methods=rule.methods - {'OPTIONS'})

