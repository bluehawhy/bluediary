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


@app.post('/auth/request')
def send():
    email = address()
    source = digest(request.remote_addr or 'local')
    code = f'{secrets.randbelow(1000000):06d}'
    signature = otp_hash(email, code)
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
        db.execute("""INSERT INTO bd_codes(email,digest) VALUES(%s,%s)
            ON CONFLICT(email) DO UPDATE SET digest=excluded.digest,issued=now(),attempts=0""",
            (email,signature))
    msg = EmailMessage()
    msg['Subject'] = '블루다이어리 이메일 인증번호'
    msg['From'], msg['To'] = SENDER, email
    msg.set_content(f'블루다이어리 인증번호는 {code}입니다.\n10분 안에 입력해 주세요.\n'
                    '이메일을 연결하면 이 기기와 계정의 기록이 합쳐집니다.\n'
                    '직접 요청하지 않았다면 이 메일을 무시해 주세요. 인증번호는 다른 사람에게 알려주지 마세요.')
    try:
        with smtplib.SMTP_SSL('smtp.resend.com', 465, timeout=12, context=ssl.create_default_context()) as smtp:
            smtp.login('resend', MAIL_KEY.strip())
            smtp.send_message(msg)
    except (OSError, smtplib.SMTPException) as exc:
        app.logger.warning('mail delivery failed: %s', type(exc).__name__)
        with connect() as db:
            db.execute('DELETE FROM bd_codes WHERE email=%s AND digest=%s', (email,signature))
        abort(502)
    return jsonify(sent=True)


@app.post('/auth/verify')
def verify():
    email = address()
    code = payload().get('code')
    if not isinstance(code,str) or not re.fullmatch('[0-9]{6}',code):
        abort(400)
    with connect() as db:
        row = db.execute("""SELECT digest FROM bd_codes WHERE email=%s AND attempts<5
            AND issued>now()-interval '10 minutes' FOR UPDATE""", (email,)).fetchone()
        if not row or not hmac.compare_digest(row[0],otp_hash(email,code)):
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
                         methods=rule.methods)

