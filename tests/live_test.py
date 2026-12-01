"""Pruebas en vivo: las lanza scripts/verify_e2e.sh dentro del contenedor verificador."""
import base64
import hashlib
import hmac
import json
import os
import re
import socket
import ssl
import struct
import subprocess
import time
from pathlib import Path

import pytest

from smoke_test import FLEET, GPOS

LIVE = os.environ.get("LANGUSTINO_LIVE") == "1"
STAGING = os.environ.get("LANGUSTINO_STAGING") == "1"
STATE = Path("/state")
BASE = "langustino-antipinzas.duckdns.org"
APPS = {
    "erp": "/web/login", "lms": "/login/index.php", "intranet": "/login",
    "mail": "/", "helpdesk": "/", "grafana": "/login",
}
LINUX = {n: ip for n, (_, ip, _) in FLEET.items() if n != "SRVDEVAD001"}
AD_IP = "10.0.30.10"
PROXY = "http://10.8.0.1:3128"
live = pytest.mark.skipif(not LIVE, reason="requiere LANGUSTINO_LIVE=1")


def sh(*cmd, stdin=None, timeout=60):
    return subprocess.run(cmd, input=stdin, capture_output=True, text=True, timeout=timeout)


def state(name):
    return json.loads((STATE / "state" / name).read_text(encoding="utf-8"))


def secrets():
    out = {}
    for line in (STATE / "secrets.env").read_text(encoding="utf-8").splitlines():
        key, _, value = line.partition("=")
        out[key] = value.strip()
    return out


def totp(secret, at=None):
    step = int((at or time.time()) // 30)
    digest = hmac.new(base64.b32decode(secret), struct.pack(">Q", step), hashlib.sha1).digest()
    pos = digest[-1] & 15
    return "%06d" % ((struct.unpack(">I", digest[pos:pos + 4])[0] & 0x7FFFFFFF) % 10 ** 6)


def next_window():
    """Espera una ventana TOTP nueva: el servidor rechaza codigos ya usados y limita la tasa."""
    time.sleep(31 - time.time() % 30)


class Vpn:
    def __init__(self, user, password):
        self.user, self.password, self.proc, self.log = user, password, None, ""

    def start(self):
        auth = Path(f"/tmp/auth-{self.user}")
        auth.write_text(f"{self.user}\n{self.password}\n")
        auth.chmod(0o600)
        log = Path(f"/tmp/ovpn-{self.user}.log")
        log.write_text("")
        self.proc = subprocess.Popen(
            ["openvpn", "--config", f"/state/{self.user}.ovpn", "--auth-user-pass", str(auth),
             "--auth-retry", "none", "--connect-retry-max", "2"],
            stdout=log.open("w"), stderr=subprocess.STDOUT)
        end = time.time() + 60
        while time.time() < end:
            self.log = log.read_text(errors="replace")
            if "Initialization Sequence Completed" in self.log:
                return "OK"
            if "AUTH_FAILED" in self.log:
                self.stop()
                return "AUTH_FAILED"
            if self.proc.poll() is not None:
                return "EXIT"
            time.sleep(1)
        return "TIMEOUT"

    def stop(self):
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            self.proc.wait(20)


def tcp_open(host, port, timeout=4):
    try:
        with socket.create_connection((host, port), timeout):
            return True
    except OSError:
        return False


def ssh(ip, command, stdin=None, timeout=90):
    key = Path("/tmp/key.pem")
    if not key.exists():
        key.write_text((STATE / "labsuser.pem").read_text().replace("\r", ""))
        key.chmod(0o600)
    return sh("ssh", "-i", str(key), "-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null",
              "-o", "LogLevel=ERROR", "-o", "ConnectTimeout=10", "-o", "BatchMode=yes",
              f"ubuntu@{ip}", command, stdin=stdin, timeout=timeout)


def psql(db, query):
    res = ssh(FLEET["SRVDEVDB001"][1], f"cd / && sudo -u postgres psql -qAt -d {db}", stdin=query)
    assert res.returncode == 0, res.stderr
    return res.stdout.strip()


def http(url, *extra):
    """Codigo HTTP (o 000). Verifica el certificado salvo en modo staging."""
    insecure = ["-k"] if STAGING else []
    res = sh("curl", "-sS", "-o", "/dev/null", "-m", "25", "-w", "%{http_code}", *insecure, *extra, url)
    return res.stdout.strip(), res.stderr.strip()


def edge_ip():
    return next(i["PublicIpAddress"] for i in state("instances.json")
                if i["PrivateIpAddress"] == "10.0.10.10")


@pytest.fixture(scope="session")
def vpn_negative():
    """Antes del tunel admin: TOTP errado y codigo reutilizado deben fallar."""
    sec, out = secrets(), {}
    next_window()
    out["wrong"] = Vpn("vpnadmin", sec["VPN_ADMIN_PASSWORD"] + "000000").start()
    out["nototp"] = Vpn("vpnadmin", sec["VPN_ADMIN_PASSWORD"]).start()
    return out


@pytest.fixture(scope="session")
def vendedor(vpn_negative):
    """Tunel de vendedor: se conecta, mide su alcance y se cierra."""
    sec, out = secrets(), {}
    next_window()  # TOTP valido con clave AD errada: debe fallar en el segundo paso
    out["badpw"] = Vpn("vendedor", "Clave.Errada.99" + totp(sec["VPN_USER_TOTP"])).start()
    next_window()
    code = totp(sec["VPN_USER_TOTP"])
    first = Vpn("vendedor", sec["VPN_USER_PASSWORD"] + code)
    out["login"] = first.start()
    out["addr"] = sh("ip", "-4", "-o", "addr").stdout
    out["ssh"] = [tcp_open(ip, 22) for ip in LINUX.values()]
    out["db"], out["rdp"] = tcp_open("10.0.30.20", 5432), tcp_open(AD_IP, 3389)
    out["proxy"] = tcp_open("10.8.0.1", 3128)
    first.stop()
    out["reuse"] = Vpn("vendedor", sec["VPN_USER_PASSWORD"] + code).start()
    return out


@pytest.fixture(scope="session")
def admin(vendedor):
    sec = secrets()
    next_window()
    tunnel = Vpn("vpnadmin", sec["VPN_ADMIN_PASSWORD"] + totp(sec["VPN_ADMIN_TOTP"]))
    status = tunnel.start()
    assert status == "OK", f"{status}: {tunnel.log[-600:]}"
    yield tunnel
    tunnel.stop()


@pytest.fixture(scope="session")
def selfcheck(admin):
    sec = secrets()
    res = smb("NETLOGON", "soporte01", sec["AD_SUPPORT_PASSWORD"], "get selfcheck.json -")
    assert res.returncode == 0, res.stdout + res.stderr
    return json.loads(re.search(r"\{.*\}", res.stdout, re.S).group(0))


def smb(share, user, password, command, *extra):
    auth = Path(f"/tmp/smb-{user}")
    auth.write_text(f"username={user}\npassword={password}\ndomain=LANGUSTINO\n")
    return sh("smbclient", f"//{AD_IP}/{share}", "-A", str(auth), "-m", "SMB3_11",
              "--client-protection=encrypt", "-c", command, *extra)


@live
class TestLive:
    # ---------------------------------------------------------------- REQ-RED
    def test_live_red_fleet(self):
        found = {next(t["Value"] for t in i["Tags"] if t["Key"] == "Name"): i for i in state("instances.json")}
        assert set(found) == set(FLEET)
        for name, (kind, ip, _) in FLEET.items():
            inst = found[name]
            assert (inst["InstanceType"], inst["PrivateIpAddress"], inst["State"]["Name"]) == (kind, ip, "running")
            assert ("PublicIpAddress" in inst) == (name == "SRVDEVEDG001")
        checks = state("status.json")
        assert len(checks) == 6
        assert all(c["InstanceStatus"]["Status"] == c["SystemStatus"]["Status"] == "ok" for c in checks)
        assert state("stack.json")[0] in ("CREATE_COMPLETE", "UPDATE_COMPLETE")

    def test_live_red_security_groups(self):
        for group in state("sgs.json"):
            if group["GroupName"] == "default":
                continue
            for rule in group["IpPermissions"]:
                world = any(r["CidrIp"] == "0.0.0.0/0" for r in rule["IpRanges"]) or rule["Ipv6Ranges"]
                if world:
                    assert (rule["IpProtocol"], rule["FromPort"]) in (
                        ("tcp", 80), ("tcp", 443), ("udp", 1194), ("udp", 5060), ("udp", 10000))
                    assert group["GroupName"].find("EdgSg") >= 0

    def test_live_red_ports_closed_from_internet(self):
        ip = edge_ip()
        for port in (22, 3389, 3128, 5432, 25, 445, 9100):
            assert not tcp_open(ip, port), port
        assert tcp_open(ip, 443)

    def test_live_red_private_unreachable_without_vpn(self):
        for ip in list(LINUX.values()) + [AD_IP]:
            assert not tcp_open(ip, 22, 2) and not tcp_open(ip, 3389, 2)

    def test_live_red_vpn_rejects_bad_2fa(self, vpn_negative):
        assert vpn_negative == {"wrong": "AUTH_FAILED", "nototp": "AUTH_FAILED"}

    def test_live_red_vpn_password_checked_in_ad(self, vendedor, admin):
        assert vendedor["badpw"] == "AUTH_FAILED" and vendedor["login"] == "OK"
        res = ssh("10.8.0.1", "grep -c ^vendedor: /etc/passwd; sudo getent shadow vendedor | cut -d: -f2")
        assert res.stdout.split() == ["1", "!"], res.stdout  # sin clave local
        res = ssh("10.8.0.1", "sudo journalctl -u openvpn-server@langustino --since -20min | grep -c 'PLUGIN_AUTH_USER_PASS_VERIFY'")
        assert int(res.stdout.split()[0]) >= 1

    def test_live_red_vpn_vendor_least_privilege(self, vendedor):
        assert vendedor["login"] == "OK" and "10.8.1." in vendedor["addr"]
        assert not any(vendedor["ssh"]) and not vendedor["db"] and not vendedor["rdp"]
        assert vendedor["proxy"]

    def test_live_red_vpn_rejects_reused_code(self, vendedor):
        assert vendedor["reuse"] == "AUTH_FAILED"

    def test_live_red_vpn_admin_reaches_management(self, admin):
        assert "10.8.0.10" in sh("ip", "-4", "-o", "addr").stdout
        for name, ip in LINUX.items():
            res = ssh(ip if name != "SRVDEVEDG001" else "10.8.0.1", "hostname")
            assert res.stdout.strip() == name, res.stderr
        assert tcp_open(AD_IP, 3389)
        assert not tcp_open("10.0.30.20", 5432)

    # ---------------------------------------------------------------- REQ-SEC
    def test_live_sec_nine_gpos(self, selfcheck):
        assert sorted(selfcheck["gpos"]) == sorted(GPOS)
        Path("/tmp/ldap.pw").write_text(secrets()["AD_SUPPORT_PASSWORD"])
        res = sh("ldapsearch", "-x", "-LLL", "-H", f"ldap://{AD_IP}", "-D", "soporte01@langustino.local",
                 "-y", "/tmp/ldap.pw", "-b", "DC=langustino,DC=local",
                 "(objectClass=groupPolicyContainer)", "displayName")
        if res.returncode == 0:
            assert all(g in res.stdout for g in GPOS)
        else:  # LDAP sin firma puede estar vetado: entonces se exige el rechazo explicito
            assert "Strong" in res.stderr or "stronger" in res.stderr, res.stderr

    def test_live_sec_account_policy(self, selfcheck):
        assert selfcheck["minLength"] >= 10 and selfcheck["complexity"] is True
        assert selfcheck["lockout"] == 3 and selfcheck["lockoutDuration"] == 0
        assert selfcheck["guestEnabled"] is False

    def test_live_sec_proxy_gpo(self, selfcheck):
        assert selfcheck["proxy"] == "10.0.10.10:3128"

    def test_live_sec_lockout_support_unlock(self, admin):
        """3 intentos fallidos bloquean; solo soporte desbloquea."""
        sec = secrets()
        good = sec["AD_USER_PASSWORD"]
        for _ in range(3):
            smb("NETLOGON", "operario01", "Clave.Errada.99", "ls")
        locked = smb("NETLOGON", "operario01", good, "ls")
        assert "ACCOUNT_LOCKED_OUT" in locked.stdout + locked.stderr, locked.stdout
        pw = Path("/tmp/ldap.pw")
        pw.write_text(sec["AD_SUPPORT_PASSWORD"])
        ldif = ("dn: CN=operario01,OU=Normales,OU=Usuarios,DC=langustino,DC=local\n"
                "changetype: modify\nreplace: lockoutTime\nlockoutTime: 0\n")
        env = dict(os.environ, LDAPTLS_CACERT="/state/pki/ca.crt", LDAPTLS_REQCERT="demand")
        res = subprocess.run(["ldapmodify", "-x", "-H", "ldaps://srvdevad001.langustino.local",
                              "-D", "soporte01@langustino.local", "-y", str(pw)],
                             input=ldif, capture_output=True, text=True, timeout=40, env=env)
        assert res.returncode == 0, res.stderr
        again = smb("NETLOGON", "operario01", good, "ls")
        assert again.returncode == 0, again.stdout

    def test_live_sec_gpo_files(self, admin):
        sec = secrets()
        res = smb("SYSVOL", "soporte01", sec["AD_SUPPORT_PASSWORD"], "cd langustino.local/Policies; recurse ON; ls")
        assert res.stdout.count("GptTmpl.inf") >= 4 and "Drives.xml" in res.stdout
        assert res.stdout.count("Registry.pol") + res.stdout.count("registry.pol") >= 4

    def test_live_sec_repo_support_only(self, admin, selfcheck):
        sec = secrets()
        ok = smb("approved-software", "soporte01", sec["AD_SUPPORT_PASSWORD"], "ls")
        assert ok.returncode == 0 and "LEEME.txt" in ok.stdout, ok.stdout
        bad = smb("approved-software", "operario01", sec["AD_USER_PASSWORD"], "ls")
        assert bad.returncode != 0 and "ACCESS_DENIED" in bad.stdout + bad.stderr
        assert selfcheck["smbEncrypted"] is True and selfcheck["smb1"] is False
        old = sh("smbclient", f"//{AD_IP}/approved-software", "-A", "/tmp/smb-soporte01", "-m", "NT1",
                 "--option=client min protocol=NT1", "-c", "ls")
        assert old.returncode != 0

    def test_live_sec_ftps_requires_tls(self, admin):
        sec = secrets()
        conf = Path("/tmp/ftp.conf")  # credenciales por archivo: nunca en argv ni en la salida de pytest
        conf.write_text('user = "LANGUSTINO\\\\soporte01:%s"\n' % sec["AD_SUPPORT_PASSWORD"])
        url = f"ftp://{AD_IP}/LEEME.txt"
        assert sh("curl", "-sS", "-m", "20", "-K", str(conf), url).returncode != 0
        res = sh("curl", "-sS", "-k", "-m", "30", "--ssl-reqd", "-K", str(conf), url)
        assert "soporte" in res.stdout, res.stderr
        conf.write_text('user = "LANGUSTINO\\\\operario01:%s"\n' % sec["AD_USER_PASSWORD"])
        assert sh("curl", "-sS", "-k", "-m", "30", "--ssl-reqd", "-K", str(conf), url).returncode != 0

    @pytest.mark.parametrize("host", ["www.facebook.com", "www.instagram.com", "www.netflix.com", "www.youtube.com",
                                      "www.pornhub.com", "www.xvideos.com"])
    def test_live_sec_squid_blocks(self, admin, host):
        assert http(f"http://{host}/", "-x", PROXY)[0] == "403"
        res = sh("curl", "-sS", "-o", "/dev/null", "-m", "20", "-w", "%{http_connect}", "-x", PROXY, f"https://{host}/")
        assert res.stdout.strip() == "403"

    def test_live_sec_squid_allows_and_protects(self, admin):
        assert http("https://example.com/", "-x", PROXY)[0] == "200"
        assert http("http://10.0.20.30:9090/", "-x", PROXY)[0] == "403"

    # ---------------------------------------------------------------- HTTPS
    @pytest.mark.parametrize("app", sorted(APPS))
    def test_live_https_letsencrypt(self, app):
        code, err = http(f"https://{app}.{BASE}{APPS[app]}")
        assert code in ("200", "302"), f"{code} {err}"
        if STAGING:
            return
        ctx = ssl.create_default_context()
        with socket.create_connection((f"{app}.{BASE}", 443), 15) as raw:
            with ctx.wrap_socket(raw, server_hostname=f"{app}.{BASE}") as tls:
                issuer = dict(x[0] for x in tls.getpeercert()["issuer"])
        assert issuer["organizationName"] == "Let's Encrypt"

    # ---------------------------------------------------------------- REQ-COM
    def test_live_com_odoo_modules(self, admin):
        rows = psql("odoo_db", "SELECT name FROM ir_module_module WHERE state='installed' "
                               "AND name IN ('mrp','purchase','sale_management','account','hr') ORDER BY 1;")
        assert rows.split() == ["account", "hr", "mrp", "purchase", "sale_management"]

    def test_live_com_ivr_agi(self, admin):
        cmd = ("sudo docker exec -i -u asterisk ops-asterisk-1 /usr/share/asterisk/agi-bin/consulta_pedido.py {} {} >/dev/null && "
               "sudo docker exec ops-asterisk-1 tail -n1 /var/log/asterisk/ivr.log")
        ip = FLEET["SRVDEVOPS001"][1]
        for nit, order, expected in (("900123456", "1001", "OK"), ("900123456", "9999", "NOT_FOUND"), ("1", "1", "INVALID")):
            res = ssh(ip, cmd.format(nit, order), stdin="\n200 result=1\n200 result=1\n")
            row = json.loads(res.stdout.strip().splitlines()[-1])
            assert row["result"] == expected and row["ms"] <= 500, row

    def test_live_com_ivr_call(self, admin):
        ip = FLEET["SRVDEVOPS001"][1]
        before = ssh(ip, "sudo docker exec ops-asterisk-1 wc -l /var/log/asterisk/ivr.log").stdout.split()[0]
        res = ssh(ip, "sudo docker exec ops-asterisk-1 asterisk -rx "
                      "'channel originate Local/cliente@ivr-prueba/n extension 900@ivr-clientes'")
        assert res.returncode == 0, res.stderr
        time.sleep(30)
        tail = ssh(ip, f"sudo docker exec ops-asterisk-1 tail -n +{int(before) + 1} /var/log/asterisk/ivr.log").stdout
        rows = [json.loads(line) for line in tail.splitlines() if line.strip()]
        assert rows and rows[0]["result"] == "OK" and rows[0]["estado"] == "EN_RUTA" and rows[0]["ms"] <= 500, rows

    def test_live_com_mail_policy(self, admin):
        sec = secrets()
        script = MAIL_PROBE.replace("@PASS@", sec["MAIL_USER_PASSWORD"]).replace("@BASE@", BASE)
        res = ssh(FLEET["SRVDEVOPS001"][1], "sudo python3 -", stdin=script, timeout=150)
        assert res.returncode == 0, res.stderr
        out = json.loads(res.stdout.strip().splitlines()[-1])
        assert 500 <= out["external_in"] < 600, out
        assert 500 <= out["spoofed_in"] < 600, out
        assert out["internal"] == "delivered" and out["external_out"] == "accepted", out
        assert not tcp_open(FLEET["SRVDEVOPS001"][1], 25)

    def test_live_com_ivr_public_call(self, admin):
        """Cliente SIP real contra la IP publica del Edge (sin pasar por la VPN)."""
        ip = FLEET["SRVDEVOPS001"][1]
        count = "sudo docker exec ops-asterisk-1 sh -c 'cat /var/log/asterisk/ivr.log 2>/dev/null | wc -l'"
        before = int(ssh(ip, count).stdout.split()[0])
        public = edge_ip()
        assert public not in sh("ip", "route", "show", "table", "all").stdout
        Path("/etc/asterisk/pjsip.conf").write_text(SIP_CLIENT.format(host=public, password=secrets()["IVR_SIP_PASSWORD"]))
        Path("/etc/asterisk/extensions.conf").write_text(SIP_DIALPLAN)
        sh("asterisk")
        try:
            time.sleep(8)
            res = sh("asterisk", "-rx", "channel originate PJSIP/900@lgs extension s@prueba")
            assert res.returncode == 0, res.stderr
            time.sleep(35)
            tail = ssh(ip, f"sudo docker exec ops-asterisk-1 tail -n +{before + 1} /var/log/asterisk/ivr.log").stdout
        finally:
            sh("asterisk", "-rx", "core stop now")
        rows = [json.loads(line) for line in tail.splitlines() if line.strip()]
        assert rows and rows[0]["result"] == "OK" and rows[0]["estado"] == "EN_RUTA", rows

    def test_live_com_sip_bruteforce_banned(self, admin):
        public = edge_ip()
        mine = sh("curl", "-sS", "-m", "15", "https://checkip.amazonaws.com").stdout.strip()
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
            for n in range(80):  # REGISTER bien formados: un SIP ALG intermedio descarta basura
                sock.sendto(sip_register(public, n), (public, 5060))
                time.sleep(0.1)
        try:
            banned = ""
            for _ in range(10):
                time.sleep(3)
                banned = ssh("10.8.0.1", "sudo fail2ban-client status langustino-sip").stdout
                if mine in banned:
                    break
            assert mine in banned, banned
        finally:
            ssh("10.8.0.1", f"sudo fail2ban-client set langustino-sip unbanip {mine}")

    def test_live_com_helpdesk_mail(self, admin):
        """Zammad notifica por el correo corporativo hasta el buzon de soporte."""
        tag = f"lgs-{int(time.time())}"
        ip = FLEET["SRVDEVOPS001"][1]
        ruby = ("c = Channel.find_by(area: 'Email::Notification', active: true); "
                f"c.deliver({{to: 'soporte@{BASE}', from: Setting.get('notification_sender'), subject: '{tag}', "
                "body: 'ticket de prueba', content_type: 'text/plain'}, true)")
        res = ssh(ip, "sudo docker exec -i ops-zammad-railsserver-1 sh -c 'cat > /tmp/n.rb' && "
                      "sudo docker exec ops-zammad-railsserver-1 /docker-entrypoint.sh rails r /tmp/n.rb",
                  stdin=ruby, timeout=180)
        assert res.returncode == 0, res.stderr[-1500:]
        probe = MAIL_FIND.replace("@PASS@", secrets()["MAIL_USER_PASSWORD"]).replace("@BASE@", BASE).replace("@TAG@", tag)
        res = ssh(ip, "sudo python3 -", stdin=probe, timeout=120)
        assert res.stdout.strip() == "delivered", res.stdout + res.stderr

    def test_live_com_helpdesk(self, admin):
        assert psql("zammad_db", "SELECT count(*) FROM groups WHERE name IN ('Soporte L1','Soporte L2');") == "2"
        assert psql("zammad_db", "SELECT count(*) FROM users u JOIN roles_users r ON r.user_id=u.id "
                                 f"JOIN roles o ON o.id=r.role_id WHERE o.name='Admin' AND u.login='admin@{BASE}';") == "1"

    # ---------------------------------------------------------------- REQ-OP
    def test_live_op_s3_static(self):
        insecure = ["-k"] if STAGING else []
        res = sh("curl", "-sS", "-m", "20", *insecure, f"https://lms.{BASE}/static/estado.html")
        assert "Amazon S3" in res.stdout, res.stdout + res.stderr
        bucket = next(o["OutputValue"] for o in state("stack.json")[1] if o["OutputKey"] == "BucketName")
        for key in ("static/estado.html", "bootstrap/bundle.tgz"):
            assert http(f"https://{bucket}.s3.us-east-1.amazonaws.com/{key}")[0] == "403"

    def test_live_op_intranet_requires_login(self):
        insecure = ["-k"] if STAGING else []
        res = sh("curl", "-sS", "-m", "20", "-H", "Content-Type: application/json", *insecure, "-d",
                 '{"query":"{pages{list{id title}}}"}', f"https://intranet.{BASE}/graphql")
        data = json.loads(res.stdout)
        assert not ((data.get("data") or {}).get("pages") or {}).get("list"), data

    # ---------------------------------------------------------------- base de datos
    def test_live_db_single_engine(self, admin):
        ip = FLEET["SRVDEVDB001"][1]
        assert psql("postgres", "SHOW server_version;").startswith("16")
        dbs = psql("postgres", "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname<>'postgres' ORDER BY 1;")
        assert dbs.split() == ["ivr_db", "mail_db", "moodle_db", "odoo_db", "wiki_db", "zammad_db"]
        for db in ("ivr_db", "mail_db", "moodle_db", "odoo_db", "wiki_db", "zammad_db"):
            assert psql(db, "SELECT count(*) FROM pg_largeobject_metadata;") == "0"
        assert psql("postgres", "SELECT count(*) FROM pg_stat_ssl s JOIN pg_stat_activity a USING (pid) "
                                "WHERE a.client_addr IS NOT NULL AND NOT s.ssl;") == "0"
        assert psql("wiki_db", 'SELECT count(*) FROM "assetData";') == "0"
        assert "File" in psql("zammad_db", "SELECT state_current FROM settings WHERE name='storage_provider';")
        assert psql("zammad_db", "SELECT count(*) FROM store_provider_dbs;") == "0"
        res = ssh(ip, "dpkg -l | grep -Ec '^ii +(docker-ce|apache2|nginx|samba|vsftpd|mysql-server|mariadb-server) ' ; "
                      "sudo ss -Hltn | awk '{print $4}'")
        lines = res.stdout.split()
        assert lines[0] == "0"
        ports = {line.rsplit(":", 1)[1] for line in lines[1:]}
        assert ports <= {"22", "53", "5432", "9100", "12345"}, ports
        for pattern in ("*.jpg", "*.mp4", "*.pdf", "*.docx"):
            found = ssh(ip, f"sudo find /srv /home /var/www /opt/langustino -name '{pattern}' 2>/dev/null | wc -l")
            assert found.stdout.strip() == "0"

    # ---------------------------------------------------------------- respaldos
    def test_live_op_backups_in_s3(self, admin):
        keys = [(o["Key"], o["Size"]) for o in state("backups.json")]
        jobs = {"erp": ("odoo_db", "odoo-filestore"), "cld": ("moodle_db", "wiki_db"),
                "ops": ("zammad_db", "mail_db", "ivr_db")}
        for role, names in jobs.items():
            for name in names:
                found = [k for k, size in keys if k.startswith(f"backups/{role}/{name}/") and size > 0]
                assert found, (name, keys)

    def test_live_op_backup_restorable(self, admin):
        bucket = next(o["OutputValue"] for o in state("stack.json")[1] if o["OutputKey"] == "BucketName")
        latest = sorted(o["Key"] for o in state("backups.json") if o["Key"].startswith("backups/ops/ivr_db/"))[-1]
        res = ssh(FLEET["SRVDEVOPS001"][1],
                  f"aws --no-sign-request --region us-east-1 s3api get-object --bucket {bucket} --key {latest} "
                  "/tmp/r.dump >/dev/null && pg_restore -l /tmp/r.dump | grep -c 'TABLE DATA public pedidos'; rm -f /tmp/r.dump")
        assert res.stdout.strip() == "1", res.stdout + res.stderr

    # ---------------------------------------------------------------- SIEM
    def test_live_adm_siem_alert(self, admin):
        state_of = {}
        for _ in range(24):
            sh("curl", "-sS", "-o", "/dev/null", "-m", "15", "-x", PROXY, "https://anydesk.com/")
            res = sh("curl", "-sS", "-m", "20", "http://10.0.20.30:3100/prometheus/api/v1/rules")
            groups = json.loads(res.stdout)["data"]["groups"]
            state_of = {r["name"]: r["state"] for g in groups for r in g["rules"]}
            if state_of.get("HerramientaRemota") == "firing":
                break
            time.sleep(10)
        assert set(state_of) == {"HerramientaRemota", "BloqueoCuenta", "FallosAutenticacion"}, state_of
        assert state_of["HerramientaRemota"] == "firing", state_of

    # ---------------------------------------------------------------- REQ-ADM
    def test_live_adm_os(self, admin, selfcheck):
        for name, ip in LINUX.items():
            res = ssh(ip if name != "SRVDEVEDG001" else "10.8.0.1", ". /etc/os-release; echo $ID $VERSION_ID")
            assert res.stdout.strip() == "ubuntu 22.04"
        assert "Windows Server 2022" in selfcheck["os"]

    def test_live_adm_remote_tools_blocked(self, admin, selfcheck):
        assert selfcheck["remoteDenied"] == 4
        for host in ("www.teamviewer.com", "anydesk.com", "www.logmein.com", "remotedesktop.google.com"):
            res = sh("curl", "-sS", "-o", "/dev/null", "-m", "20", "-w", "%{http_connect}", "-x", PROXY, f"https://{host}/")
            assert res.stdout.strip() == "403", host

    def test_live_adm_remote_management(self, admin, selfcheck):
        assert selfcheck["nla"] == 1 and selfcheck["winrm"] == "Stopped"
        for name, ip in LINUX.items():
            res = ssh(ip if name != "SRVDEVEDG001" else "10.8.0.1",
                      "sudo sshd -T | grep -E '^(passwordauthentication|permitrootlogin) '; systemctl is-active fail2ban ufw")
            assert "passwordauthentication no" in res.stdout and "permitrootlogin no" in res.stdout
            assert res.stdout.split().count("active") == 2

    def test_live_adm_loki_six_hosts(self, admin):
        start = int((time.time() - 3600) * 1e9)
        res = sh("curl", "-sS", "-m", "20", "-G", "http://10.0.20.30:3100/loki/api/v1/label/host/values",
                 "--data-urlencode", f"start={start}")
        assert set(json.loads(res.stdout)["data"]) >= set(FLEET)

    def test_live_adm_prometheus_four_signals(self, admin):
        def prom(expr):
            res = sh("curl", "-sS", "-m", "20", "-G", "http://10.0.20.30:9090/api/v1/query", "--data-urlencode", f"query={expr}")
            return {r["metric"]["host"]: float(r["value"][1]) for r in json.loads(res.stdout)["data"]["result"]}

        assert prom("up") == {name: 1.0 for name in FLEET}
        assert all(age <= 60 for age in prom("time() - timestamp(up)").values())
        for nix, win in (("node_cpu_seconds_total", "windows_cpu_time_seconds_total"),
                         ("node_memory_MemAvailable_bytes", "windows_memory_available_bytes"),
                         ("node_filesystem_avail_bytes", "windows_logical_disk_free_bytes"),
                         ("node_network_receive_bytes_total", "windows_net_bytes_total")):
            assert set(prom(f'max by (host) ({{__name__=~"{nix}|{win}"}})')) == set(FLEET), nix

    def test_live_adm_disk_under_80(self, admin):
        for volume in state("volumes.json"):
            assert volume["VolumeType"] == "gp2" and volume["Size"] <= 35
        expr = ('max by (host) ((1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) * 100) '
                'or max by (host) ((1 - windows_logical_disk_free_bytes{volume="C:"} / windows_logical_disk_size_bytes{volume="C:"}) * 100)')
        res = sh("curl", "-sS", "-m", "20", "-G", "http://10.0.20.30:9090/api/v1/query", "--data-urlencode", f"query={expr}")
        usage = {r["metric"]["host"]: float(r["value"][1]) for r in json.loads(res.stdout)["data"]["result"]}
        assert set(usage) == set(FLEET) and max(usage.values()) < 80, usage


def sip_register(host, n):
    return "\r\n".join([
        f"REGISTER sip:{host} SIP/2.0", f"Via: SIP/2.0/UDP 192.0.2.10:5062;branch=z9hG4bK-lgs{n};rport",
        "Max-Forwards: 70", f"From: <sip:intruso@{host}>;tag=lgs{n}", f"To: <sip:intruso@{host}>",
        f"Call-ID: lgs-{n}@192.0.2.10", f"CSeq: {n + 1} REGISTER", "Contact: <sip:intruso@192.0.2.10:5062>",
        "Content-Length: 0", "", ""]).encode()


SIP_CLIENT = """[transport-udp]
type=transport
protocol=udp
bind=0.0.0.0:5062

[lgs]
type=endpoint
context=prueba
disallow=all
allow=ulaw
outbound_auth=lgs-auth
aors=lgs
from_user=cliente
dtmf_mode=rfc4733
direct_media=no

[lgs-auth]
type=auth
auth_type=userpass
username=cliente
password={password}

[lgs]
type=aor
contact=sip:{host}:5060
"""

SIP_DIALPLAN = """[prueba]
exten => s,1,Wait(6)
 same => n,SendDTMF(900123456#,200)
 same => n,Wait(5)
 same => n,SendDTMF(1001#,200)
 same => n,Wait(8)
 same => n,Hangup()
"""

MAIL_FIND = '''
import imaplib, ssl, time
base, pw, tag = "@BASE@", "@PASS@", "@TAG@"
ctx = ssl.create_default_context(cafile="/opt/langustino/mail/tls/mail.crt")
ctx.check_hostname = False
result = "missing"
for _ in range(12):
    with imaplib.IMAP4("127.0.0.1", 143) as i:
        i.starttls(ctx)
        i.login("soporte@" + base, pw)
        i.select("INBOX")
        if i.search(None, "SUBJECT", tag)[1][0]:
            result = "delivered"
            break
    time.sleep(5)
print(result)
'''

MAIL_PROBE = '''
import imaplib, json, smtplib, ssl, time, uuid
from email.message import EmailMessage
base, pw, out = "@BASE@", "@PASS@", {}
ctx = ssl.create_default_context(cafile="/opt/langustino/mail/tls/mail.crt")
ctx.check_hostname = False
def unauth(sender):
    try:
        with smtplib.SMTP("127.0.0.1", 25, timeout=20) as s:
            s.ehlo("ext.example.com")
            s.mail(sender)
            return s.rcpt("soporte@" + base)[0]
    except smtplib.SMTPResponseException as e:
        return e.smtp_code
def msg(to, subject):
    m = EmailMessage()
    m["From"], m["To"], m["Subject"] = "operario@" + base, to, subject
    m.set_content("prueba")
    return m
def send(to, subject):
    with smtplib.SMTP("127.0.0.1", 587, timeout=30) as s:
        s.starttls(context=ctx)
        s.login("operario@" + base, pw)
        s.send_message(msg(to, subject))
out["external_in"] = unauth("alguien@gmail.com")
out["spoofed_in"] = unauth("operario@" + base)
tag = uuid.uuid4().hex
send("soporte@" + base, tag)
out["internal"] = "missing"
for _ in range(12):
    with imaplib.IMAP4("127.0.0.1", 143) as i:
        i.starttls(ctx)
        i.login("soporte@" + base, pw)
        i.select("INBOX")
        if i.search(None, "SUBJECT", tag)[1][0]:
            out["internal"] = "delivered"
            break
    time.sleep(5)
send("nadie@example.com", "salida")
out["external_out"] = "accepted"
print(json.dumps(out))
'''
