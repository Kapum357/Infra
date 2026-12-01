"""Suite LANgustino DEV (AntiPinzas).

Offline: valida plantilla, scripts y configuracion sin tocar AWS.
Live:    LANGUSTINO_LIVE=1, lanzada por scripts/verify_e2e.sh dentro del contenedor verificador.
"""
import importlib.util
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]

# nombre -> (tipo, ip, GB)
FLEET = {
    "SRVDEVEDG001": ("t3.micro", "10.0.10.10", 20),
    "SRVDEVAD001": ("t3.small", "10.0.30.10", 35),
    "SRVDEVDB001": ("t3.small", "10.0.30.20", 30),
    "SRVDEVERP001": ("t3.medium", "10.0.20.10", 25),
    "SRVDEVCLD001": ("t3.small", "10.0.20.20", 25),
    "SRVDEVOPS001": ("t3.medium", "10.0.20.30", 35),
}
REMOTE_TOOLS = ("teamviewer", "anydesk", "logmein", "remoting_host")


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


# Una GPO por politica del enunciado (README.md, REQ-SEC-01), mas la de proxy de REQUERIMIENTOS.md (REQ-SEC-02).
GPOS = (
    "GPO_Wallpaper", "GPO_NoPanelControl", "GPO_NoCMD", "GPO_DisableGuest", "GPO_PasswordPolicy_10Char_Complex",
    "GPO_Lockout_3Attempts_SupportUnlock", "GPO_AppLocker_NoRemoteTools", "GPO_SoftwareRepo_SupportOnly",
    "GPO_ProxyWeb",
)


# --------------------------------------------------------------------------- plantilla
def load_template():
    yaml = pytest.importorskip("yaml")

    class Loader(yaml.SafeLoader):
        pass

    def tag(loader, suffix, node):
        if isinstance(node, yaml.ScalarNode):
            value = loader.construct_scalar(node)
        elif isinstance(node, yaml.SequenceNode):
            value = loader.construct_sequence(node, deep=True)
        else:
            value = loader.construct_mapping(node, deep=True)
        return {suffix if suffix in ("Ref", "Condition") else "Fn::" + suffix: value}

    Loader.add_multi_constructor("!", tag)
    return yaml.load(read("aws/template.yaml"), Loader=Loader)


@pytest.fixture(scope="module")
def tpl():
    return load_template()


def of_type(tpl, kind):
    return {k: v for k, v in tpl["Resources"].items() if v["Type"] == kind}


def instances(tpl):
    out = {}
    for res in of_type(tpl, "AWS::EC2::Instance").values():
        props = res["Properties"]
        name = next(t["Value"] for t in props["Tags"] if t["Key"] == "Name")
        out[name] = props
    return out


def all_ingress(tpl):
    for name, sg in of_type(tpl, "AWS::EC2::SecurityGroup").items():
        for rule in sg["Properties"].get("SecurityGroupIngress", []):
            yield name, rule
    for name, res in of_type(tpl, "AWS::EC2::SecurityGroupIngress").items():
        yield name, res["Properties"]


def covers(rule, port):
    if str(rule.get("IpProtocol")) == "-1":
        return True
    return int(rule.get("FromPort", 0)) <= port <= int(rule.get("ToPort", 65535))


def test_exactly_six_instances(tpl):
    found = instances(tpl)
    assert set(found) == set(FLEET)
    for name, (kind, ip, size) in FLEET.items():
        props = found[name]
        disk = props["BlockDeviceMappings"][0]["Ebs"]
        assert props["InstanceType"] == kind
        assert props["KeyName"] == {"Ref": "KeyName"}
        assert disk["VolumeType"] == "gp2" and disk["VolumeSize"] == size <= 35
        nic = props["NetworkInterfaces"][0] if "NetworkInterfaces" in props else props
        assert nic["PrivateIpAddress"] == ip
        assert bool(nic.get("AssociatePublicIpAddress", False)) == (name == "SRVDEVEDG001")


def test_no_forbidden_resources(tpl):
    allowed = re.compile(r"AWS::(EC2|S3|CloudFormation)::")
    for name, res in tpl["Resources"].items():
        assert allowed.match(res["Type"]), f"{name}: {res['Type']}"
        assert res["Type"] not in ("AWS::EC2::NatGateway", "AWS::CloudFormation::Stack")
    assert "IamInstanceProfile" not in read("aws/template.yaml")


def test_imdsv2_required(tpl):
    for name, props in instances(tpl).items():
        opts = props["MetadataOptions"]
        assert opts["HttpTokens"] == "required" and opts["HttpPutResponseHopLimit"] == 1, name


def test_no_admin_ports_open(tpl):
    for name, rule in all_ingress(tpl):
        world = rule.get("CidrIp") == "0.0.0.0/0" or rule.get("CidrIpv6") == "::/0"
        if world:
            for port in (22, 3389, 445, 5432, 5985, 25):
                assert not covers(rule, port), f"{name} expone {port}"
        for port in (22, 3389):
            if covers(rule, port) and rule.get("CidrIp") is not None:
                assert rule["CidrIp"] in ("10.8.0.0/24", {"Ref": "AdminCidr"}), name


def test_only_edge_is_public(tpl):
    for name, rule in all_ingress(tpl):
        if rule.get("CidrIp") == "0.0.0.0/0":
            assert name.startswith("Edg"), name


def test_db_clients_only_5432(tpl):
    rules = [(n, r) for n, r in all_ingress(tpl) if covers(r, 5432)]
    assert len(rules) == 3
    for name, rule in rules:
        assert rule["FromPort"] == rule["ToPort"] == 5432 and "SourceSecurityGroupId" in rule, name


def test_breakglass_off_by_default(tpl):
    assert tpl["Parameters"]["EnableBreakGlass"]["Default"] == "false"
    assert "/32" in tpl["Parameters"]["AdminCidr"]["AllowedPattern"]


def test_secrets_noecho(tpl):
    for name, param in tpl["Parameters"].items():
        if re.search(r"Token|Secret|Password", name):
            assert param.get("NoEcho") is True and "Default" not in param, name


def test_bucket_is_private(tpl):
    (bucket,) = of_type(tpl, "AWS::S3::Bucket").values()
    assert all(bucket["Properties"]["PublicAccessBlockConfiguration"].values())
    (policy,) = of_type(tpl, "AWS::S3::BucketPolicy").values()
    for st in policy["Properties"]["PolicyDocument"]["Statement"]:
        if st["Effect"] == "Allow":
            assert "aws:SourceVpce" in json.dumps(st["Condition"])


def test_template_sizes(tpl):
    assert len(read("aws/template.yaml").encode()) < 51200
    for name, props in instances(tpl).items():
        assert len(json.dumps(props["UserData"])) + 4096 < 16384, name


# --------------------------------------------------------------------------- repositorio
def test_folder_catalog():
    allowed = {"infra", "aws", "docker", "scripts", "config", "security", "tests", "docs"}
    top = {p.name for p in ROOT.iterdir() if p.is_dir() and not p.name.startswith((".", "__"))}
    assert top <= allowed


def sources():
    for folder in ("aws", "docker", "config", "security", "scripts"):
        yield from (p for p in (ROOT / folder).rglob("*") if p.is_file() and "__pycache__" not in p.parts)


def test_no_placeholders():
    bad = re.compile(r"\b(TODO|FIXME|CHANGEME|PLACEHOLDER|TBD)\b")
    for path in sources():
        assert not bad.search(path.read_text(encoding="utf-8")), path


def test_no_secrets_in_repo():
    bad = re.compile(r"ASIA[A-Z0-9]{16}|AKIA[A-Z0-9]{16}|PRIVATE KEY-----\s*\n[A-Za-z0-9+/]{20}")
    for path in sources():
        assert not bad.search(path.read_text(encoding="utf-8")), path
    assert "*.pem" in read(".gitignore")


def test_lf_endings():
    for path in sources():
        if path.suffix in (".sh", ".yml", ".conf", ".py") or path.name == "Caddyfile":
            assert b"\r\n" not in path.read_bytes(), path


def test_compose_no_other_db():
    for role in ("erp", "cloud", "ops"):
        text = read(f"docker/{role}/docker-compose.yml")
        images = re.findall(r"^\s*image:\s*(\S+)", text, re.M)
        assert images
        for image in images:
            assert not re.search(r"mysql|mariadb|postgres|mongo|elasticsearch|mssql", image), image
            assert ":" in image and not image.endswith(":latest"), image
        assert "10.0.30.20" in text


def test_gpo_names_implemented():
    text = read("security/gpo-hardening.ps1")
    for gpo in GPOS:
        assert f"'{gpo}'" in text, gpo


def test_brief_lists_nine_policies():
    """README.md es el enunciado: si cambia la lista de politicas, hay que revisar el PS1."""
    section = read("README.md").split("REQ-SEC-01")[1].split("REQ-SEC-02")[0]
    assert len(re.findall(r"^- ", section, re.M)) == 9


def test_nine_policies():
    """REQ-SEC-01 de README.md y REQUERIMIENTOS.md."""
    text = read("security/gpo-hardening.ps1")
    for needle in ("NoControlPanel", "Wallpaper", "DisableCMD", "AppLockerPolicy", "EnableGuestAccount = 0",
                   "MinimumPasswordLength = 10", "PasswordComplexity = 1", "LockoutBadCount = 3",
                   "LockoutDuration = -1", "lockoutTime", "EncryptData", "GG_Soporte_TI"):
        assert needle in text, needle
    for tool in REMOTE_TOOLS:
        assert tool in text.lower()


def test_proxy_gpo():
    text = read("security/gpo-hardening.ps1")
    assert "ProxyEnable" in text and "10.0.10.10:3128" in text


def test_sources_cite_only_current_truth():
    bad = re.compile(r"TI\.md|Proyecto_Infra|e21044d")
    for path in sources():
        assert not bad.search(path.read_text(encoding="utf-8")), path


def test_squid_categories():
    conf = read("config/squid/squid.conf")
    for cat, sample in (("social", ".facebook.com"), ("streaming", ".netflix.com"),
                        ("adult", ".pornhub.com"), ("remote", ".anydesk.com")):
        assert f"blocked_{cat}" in conf
        assert sample in read(f"config/squid/{cat}.acl").split()
    assert conf.index("deny blocked_social") < conf.index("allow localnet")
    assert re.search(r"http_access deny CONNECT !SSL_ports", conf)


def test_mail_rejects_external():
    text = read("scripts/bootstrap_ops.sh")
    rule = r"smtpd_recipient_restrictions\s*=\s*permit_mynetworks,\s*permit_sasl_authenticated,\s*reject\s*$"
    assert re.search(rule, text, re.M)
    assert "PERMIT_DOCKER: none" in read("docker/ops/docker-compose.yml")


def test_prometheus_scrapes_six():
    text = read("config/observability/prometheus.yml")
    for _, ip, _ in FLEET.values():
        assert ip + ":" in text
    assert re.search(r"scrape_interval:\s*15s", text)


# --------------------------------------------------------------------------- VPN contra AD
FAKE_LDAP = """#!/bin/bash
echo "$*" >> "$LDAP_LOG"
[ "$STUB_BIND" = ok ] || exit 49
printf 'dn: CN=x\\nmemberOf: CN=%s,OU=Grupos,DC=langustino,DC=local\\n' "$STUB_GROUP"
"""


def run_ad_bind(tmp_path, user, password, bind="ok", group="GG_VPN"):
    bash = bash_exe()
    if not bash:
        pytest.skip("bash no disponible")
    stub = tmp_path / "ldapsearch"
    stub.write_text(FAKE_LDAP, encoding="utf-8", newline="\n")
    stub.chmod(0o755)
    log = tmp_path / "ldap.log"
    log.write_text("")
    env = dict(os.environ, PAM_USER=user, LDAP_LOG=log.as_posix(), STUB_BIND=bind, STUB_GROUP=group,
               STUB_BIN=tmp_path.as_posix(), AD_BIND_TMP=tmp_path.as_posix())
    cmd = 'export PATH="$(cygpath -u "$STUB_BIN" 2>/dev/null || echo "$STUB_BIN"):$PATH"; bash "$0"'
    res = subprocess.run([bash, "-c", cmd, (ROOT / "scripts/ad_bind.sh").as_posix()], env=env,
                         input=password, capture_output=True, text=True, timeout=30)
    assert password == "" or password not in log.read_text(), "la clave no puede viajar en argv"
    return res.returncode, log.read_text()


def test_ad_bind_ok(tmp_path):
    code, calls = run_ad_bind(tmp_path, "vendedor", "Clave.Valida.1")
    assert code == 0 and "ldaps://srvdevad001.langustino.local" in calls


@pytest.mark.parametrize("user,password", [("vendedor", ""), ("vendedor)(uid=*", "x"), ("a b", "x"), ("", "x")])
def test_ad_bind_rejects_without_query(tmp_path, user, password):
    code, calls = run_ad_bind(tmp_path, user, password)
    assert code != 0 and calls == ""


@pytest.mark.parametrize("over", [{"bind": "bad"}, {"group": "Domain Users"}])
def test_ad_bind_rejects(tmp_path, over):
    assert run_ad_bind(tmp_path, "vendedor", "Z9.clave", **over)[0] != 0


def test_vpn_totp_before_ad():
    text = read("scripts/bootstrap_edg.sh")
    assert re.search(r"auth\s+requisite\s+pam_google_authenticator\.so", text)
    assert text.index("pam_google_authenticator.so secret") < text.index("pam_exec.so")
    assert "user = vpnadmin" in text


# --------------------------------------------------------------------------- IVR publico y respaldos
def test_sip_public_only_through_edge(tpl):
    world = {(n, r["IpProtocol"], r["FromPort"], r["ToPort"]) for n, r in all_ingress(tpl) if r.get("CidrIp") == "0.0.0.0/0"}
    assert world == {("EdgSg", "tcp", 80, 80), ("EdgSg", "tcp", 443, 443), ("EdgSg", "udp", 1194, 1194),
                     ("EdgSg", "udp", 5060, 5060), ("EdgSg", "udp", 10000, 10100)}
    edge = read("scripts/bootstrap_edg.sh")
    assert "DNAT --to-destination 10.0.20.30" in edge and "[langustino-sip]" in edge
    assert "rtpstart=10000" in read("config/asterisk/rtp.conf")


def test_backups_cover_six_databases():
    jobs = "".join(read(f"scripts/bootstrap_{r}.sh") for r in ("erp", "cld", "ops"))
    for db in ("odoo_db", "moodle_db", "wiki_db", "zammad_db", "mail_db", "ivr_db"):
        assert re.search(rf"backup_job\s+{db}\s", jobs), db
    assert "backup_job" not in read("scripts/bootstrap_db.sh")
    tool = read("scripts/backup.sh")
    assert "set -euo pipefail" in tool and "--no-sign-request" in tool and "-s " in tool


def test_siem_rules():
    rules = read("config/observability/loki-rules.yml")
    for alert in ("HerramientaRemota", "BloqueoCuenta", "FallosAutenticacion"):
        assert f"alert: {alert}" in rules


# --------------------------------------------------------------------------- AGI
def load_agi():
    spec = importlib.util.spec_from_file_location("agi", ROOT / "config/asterisk/consulta_pedido.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


@pytest.mark.parametrize("nit,pedido,ok", [
    ("900123456", "1001", True), ("9001234561", "1", True), ("12345678", "1001", False),
    ("900123456", "", False), ("900123456;--", "1001", False), ("900123456", "1 or 1=1", False),
])
def test_agi_validates_input(nit, pedido, ok):
    assert load_agi().valid(nit, pedido) is ok


@pytest.mark.parametrize("row,expected", [(("EN_RUTA",), ("OK", "EN_RUTA")), (None, ("NOT_FOUND", ""))])
def test_agi_lookup(row, expected):
    agi = load_agi()
    seen = {}

    def query(sql, params):
        seen["params"] = params
        return row

    assert agi.lookup("900123456", "1001", query) == expected
    assert seen["params"] == ("900123456", 1001)


def test_agi_db_error_is_handled():
    def boom(sql, params):
        raise RuntimeError("db down")

    assert load_agi().lookup("900123456", "1001", boom) == ("ERROR", "")


# --------------------------------------------------------------------------- reset / guard
LAB_STACK = "c220991a5572940l16789657t1w484544165869"
FAKE_AWS = """#!/bin/bash
echo "$*" >> "$AWS_STUB_LOG"
case "$*" in
  *get-caller-identity*Arn*) echo "$STUB_ARN" ;;
  *get-caller-identity*) echo "$STUB_ACCOUNT" ;;
  *describe-key-pairs*) echo "${STUB_KEY-vockey}" ;;
  *describe-stacks*) printf '%s\\n' "__LAB__" "$STUB_STACK" ;;
  *describe-vpcs*) printf '%s\\n' "$STUB_VPC" ;;
esac
exit 0
""".replace("__LAB__", LAB_STACK)
DESTRUCTIVE = re.compile(r"\b(delete-|terminate-|release-|detach-|revoke-|disassociate-|s3 rm|s3 rb)")


def bash_exe():
    if os.name == "nt":
        path = Path(os.environ.get("ProgramFiles", r"C:\Program Files")) / "Git/bin/bash.exe"
        return str(path) if path.exists() else None
    return shutil.which("bash")


@pytest.fixture
def reset(tmp_path):
    bash = bash_exe()
    if not bash:
        pytest.skip("bash no disponible")
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    stub = bin_dir / "aws"
    stub.write_text(FAKE_AWS, encoding="utf-8", newline="\n")
    stub.chmod(0o755)
    log = tmp_path / "calls.log"
    log.write_text("")

    def run(*args, **over):
        env = dict(os.environ, AWS_STUB_LOG=log.as_posix(), STUB_BIN=bin_dir.as_posix(),
                   LANGUSTINO_HOME=tmp_path.as_posix(), AWS_DEFAULT_REGION="us-east-1",
                   AWS_ACCESS_KEY_ID="ASIATESTTESTTESTTEST", AWS_SECRET_ACCESS_KEY="x",
                   AWS_SESSION_TOKEN="t", STUB_ACCOUNT="484544165869",
                   STUB_ARN="arn:aws:sts::484544165869:assumed-role/voclabs/user1",
                   STUB_STACK="", STUB_VPC="")
        env.update(over)
        script = (ROOT / "scripts/reset_sandbox.sh").as_posix()
        cmd = 'export PATH="$(cygpath -u "$STUB_BIN" 2>/dev/null || echo "$STUB_BIN"):$PATH"; bash "$0" "$@"'
        res = subprocess.run([bash, "-c", cmd, script, *args], env=env, capture_output=True, text=True,
                             encoding="utf-8", timeout=90)
        return res, log.read_text()

    return run


@pytest.mark.parametrize("over", [
    {"STUB_ARN": "arn:aws:iam::484544165869:root"},
    {"STUB_ARN": "arn:aws:iam::484544165869:user/me"},
    {"STUB_ACCOUNT": "721046591579", "STUB_ARN": "arn:aws:sts::721046591579:assumed-role/voclabs/x"},
    {"AWS_SESSION_TOKEN": ""},
    {"AWS_ACCESS_KEY_ID": "AKIATESTTESTTESTTEST"},
    {"AWS_DEFAULT_REGION": "eu-west-1"},
    {"STUB_KEY": ""},
    {"STUB_ARN": ""},
], ids=["root", "user", "denied", "notoken", "longterm", "region", "nokey", "nosession"])
def test_reset_aborts(reset, over):
    res, calls = reset("--execute", "--confirm-account", over.get("STUB_ACCOUNT", "484544165869"), **over)
    assert res.returncode != 0
    assert not DESTRUCTIVE.search(calls)


def test_reset_dry_run_never_deletes(reset):
    res, calls = reset(STUB_STACK="langustino-antipinzas-dev", STUB_VPC="vpc-own")
    assert res.returncode == 0, res.stdout + res.stderr
    assert "langustino-antipinzas-dev" in res.stdout
    assert not DESTRUCTIVE.search(calls)


@pytest.mark.parametrize("args", [("--execute",), ("--execute", "--confirm-account", "111111111111")])
def test_reset_execute_requires_confirm(reset, args):
    res, calls = reset(*args)
    assert res.returncode != 0 and not DESTRUCTIVE.search(calls)


def test_reset_skips_lab_and_is_idempotent(reset):
    args = ("--execute", "--confirm-account", "484544165869")
    res, calls = reset(*args, STUB_STACK="mi-stack")
    assert res.returncode == 0, res.stdout + res.stderr
    assert "delete-stack --stack-name mi-stack" in calls
    assert f"--stack-name {LAB_STACK}" not in calls
    res2, _ = reset(*args)
    assert res2.returncode == 0


@pytest.mark.parametrize("script", sorted(p.name for p in (ROOT / "scripts").glob("*.sh")) or ["missing"])
def test_shell_syntax(script):
    bash = bash_exe()
    if not bash:
        pytest.skip("bash no disponible")
    res = subprocess.run([bash, "-n", (ROOT / "scripts" / script).as_posix()], capture_output=True, text=True)
    assert res.returncode == 0, res.stderr
