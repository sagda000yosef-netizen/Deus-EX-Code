"""Generate missing ORACLE & PROMETHEUS buildings, drones, and _back sprites via Gemini API (with OpenAI fallback)."""

import argparse
import base64
import concurrent.futures
import json
import os
import sys
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ORIG_BASE = ROOT / "assets" / "originals"
PROC_BASE = ROOT / "assets" / "processed"

GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
GEMINI_MODEL = "gemini-nano-banana-2.1"

ORACLE_HQ = PROC_BASE / "oracle" / "buildings" / "oracle_hq.png"
ORACLE_VEH = PROC_BASE / "oracle" / "vehicles" / "oracle_vehicle.png"
ORACLE_TROOPER = PROC_BASE / "oracle" / "units" / "oracle_trooper.png"
ORACLE_CHAMPION = PROC_BASE / "oracle" / "units" / "oracle_champion.png"

PROM_HQ = PROC_BASE / "prometheus" / "buildings" / "prometheus_hq.png"
PROM_VEH = PROC_BASE / "prometheus" / "vehicles" / "prometheus_vehicle.png"
PROM_TROOPER = PROC_BASE / "prometheus" / "units" / "prometheus_trooper.png"
PROM_CHAMPION = PROC_BASE / "prometheus" / "units" / "prometheus_champion.png"

ORACLE_STYLE = (
    "Strictly match the exact 2D isometric RTS cel-shaded illustration style, 30-degree isometric angle, "
    "clean crisp dark ink outlines (#120B1F), soft top-left studio lighting, and exact ORACLE color palette "
    "from the reference images: deep royal obsidian-purple walls and armor (#3B2654, #261838, #171024), "
    "muted antique gold/brass edge trim (#9C8758, #C2AA72), and luminous glowing cyan-aqua crystals, "
    "holographic orbital rings, and energy conduits (#4CE6FF, #00D4FF). "
    "Render ONE single isolated subject centered with generous margin on a 100% pure solid white (#FFFFFF) background. "
    "Continuous closed dark outer outline around the entire silhouette. "
    "No ground cast shadow, no surrounding terrain slab, no text, no labels, no frames, and no other objects."
)

PROMETHEUS_STYLE = (
    "Strictly match the exact 2D isometric RTS cel-shaded illustration style, 30-degree isometric angle, "
    "clean crisp dark charcoal-black ink outlines (#111827) fully enclosing the entire outer silhouette, "
    "soft studio lighting, and exact PROMETHEUS color palette from the reference images: "
    "gleaming pearl-white / silver-white curved armored shells (#ECEFF4, #CBD5E1), dark charcoal-steel "
    "angular buttresses, fins, and spires (#1E242B, #2F3842), and blazing neon emerald-mint plasma torch "
    "flames, reactor cores, and energy conduits (#00FFA3, #34F5B5). "
    "Render ONE single isolated subject centered with generous margin on a 100% pure solid white (#FFFFFF) background. "
    "Continuous closed dark outer outline around every white plate so silhouette separates cleanly from white. "
    "No ground cast shadow, no surrounding terrain slab, no text, no labels, no frames, and no other objects."
)

BACK_VIEW_SUFFIX = (
    "Show the EXACT SAME subject from the reference image rotated 180 degrees to a 3/4 rear "
    "isometric view (facing away toward the upper-right NE/NW depth direction, rear thrusters/backpack/vents "
    "and rear plating clearly visible, matching every detail, proportion, weapon/turret, and color palette of the front reference)."
)


def resolve_front_ref(faction: str, asset_id: str) -> Path:
    """Find best available front reference (processed or existing original)."""
    for sub in ("buildings", "units", "vehicles"):
        p = PROC_BASE / faction / sub / f"{asset_id}.png"
        if p.exists():
            return p
    for ext in (".png", ".jpg", ".jpeg"):
        p = ORIG_BASE / faction / f"{asset_id}_orig{ext}"
        if p.exists():
            return p
    return ORACLE_HQ if faction == "oracle" else PROM_HQ


JOBS: dict[str, dict] = {
    # === ORACLE Buildings ===
    "oracle_power_plant": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Quantum Conduit Power Plant in 2D isometric view: a compact isometric quantum reactor "
            "featuring a hovering faceted glowing cyan crystal turbine at the center surrounded by thin cyan-and-gold "
            "orbital rings, flanked by obsidian-purple angled pylon walls with antique gold trim and cyan conduits. "
            + ORACLE_STYLE
        ),
    },
    "oracle_unit_factory": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Cybernetic Unit Factory building in 2D isometric view: an obsidian-purple cybernetic "
            "foundry with antique gold trim, featuring a wide angular deployment hangar bay facing front-right glowing "
            "with cyan-aqua energy inside, twin holographic assembly emitters flanking the bay, and a compact cyan crystal spire on top. "
            + ORACLE_STYLE
        ),
    },
    "oracle_mining_cave": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Crystal Mining Cave in 2D isometric view: an obsidian-purple monolith vault/cavern "
            "framed by geometric purple-and-gold arches, glowing cyan quantum crystal clusters emerging from the mouth, "
            "and an oracle crystal extractor turret mounted overhead with cyan conduits. "
            + ORACLE_STYLE
        ),
    },
    "oracle_research_center": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Prediction Research Center in 2D isometric view: a quantum observatory featuring an "
            "elevated faceted cyan crystal astrolabe orb surrounded by interlocking antique-gold and cyan holographic "
            "orbital rings, angled obsidian-purple data spires, and crisp glowing cyan telemetry windows. "
            + ORACLE_STYLE
        ),
    },
    "oracle_diplomatic_tower": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Diplomatic Comms Tower in 2D isometric view: a tall graceful obsidian-purple obelisk "
            "spire with antique gold vertical ribs, tiered glowing cyan signal channels, and a floating faceted cyan "
            "prism beacon encircled by thin gold-and-cyan orbital rings at the apex. "
            + ORACLE_STYLE
        ),
    },
    "oracle_bank": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Quantum Vault Bank in 2D isometric view: a fortified octagonal-diamond treasury with "
            "heavy dark purple and antique gold armored vault doors facing front-right, recessed glowing cyan energy locks, "
            "faceted cyan crystal containment pillars at the corners, and geometric obsidian-purple buttresses. "
            + ORACLE_STYLE
        ),
    },
    "oracle_financial_market": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Data Exchange Financial Market in 2D isometric view: an open geometric exchange pavilion "
            "with angled obsidian-purple and antique gold colonnades, a glowing faceted cyan holographic data prism "
            "floating above the central court encircled by thin gold orbital rings, and cyan trade conduits. "
            + ORACLE_STYLE
        ),
    },
    # === ORACLE Front Drones / Medevac ===
    "oracle_recon_drone": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_VEH, ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Quantum Recon Drone in 3/4 front isometric view facing lower-right: a sleek hovering "
            "diamond-shaped obsidian-purple and antique gold scout drone with swept sensor fins, a central glowing "
            "faceted cyan crystal optic lens, and thin glowing cyan anti-gravity rings underneath. "
            + ORACLE_STYLE
        ),
    },
    "oracle_maintenance_drone": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_VEH, ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Sync-Maintenance Drone in 3/4 front isometric view facing lower-right: a hovering "
            "octahedral obsidian-purple and antique gold repair drone with articulated precision servo-arms projecting "
            "a soft cyan sync-repair beam emitter, a central glowing cyan core crystal, and swept stabilizer fins. "
            + ORACLE_STYLE
        ),
    },
    "oracle_medevac_helicopter": {
        "faction": "oracle",
        "phase": "front",
        "refs": [ORACLE_VEH, ORACLE_HQ],
        "prompt": (
            "Design an ORACLE Bio-Sync Medevac VTOL Aircraft in 3/4 front isometric view facing lower-right: an "
            "elegant twin tilt-thruster isometric VTOL transport with dark obsidian-purple armored hull, antique gold "
            "wing trim, faceted glowing cyan crystal canopy cockpit, twin wingtip nacelles glowing with cyan rings, "
            "and a compact cyan recalibration pod underneath. "
            + ORACLE_STYLE
        ),
    },
    # === PROMETHEUS Buildings ===
    "prometheus_power_plant": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Plasma Torch Power Plant in 2D isometric view: a compact sci-fi plasma reactor "
            "featuring a gleaming pearl-white armored core dome venting a bright neon emerald-mint plasma torch flame "
            "at the crown, flanked by four angular dark charcoal-steel cooling buttresses with glowing emerald vents. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_unit_factory": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Synth Unit Factory in 2D isometric view: a sleek pearl-white and dark charcoal-steel "
            "assembly foundry featuring a wide angular deployment hangar bay facing front-right glowing bright emerald-mint "
            "inside, overhead white armored gantry arms, and twin sharp dark charcoal antenna spires. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_mining_cave": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Plasma Crystal Mining Cave in 2D isometric view: a heavy dark charcoal-steel and "
            "pearl-white industrial cavern entrance framed by angular steel buttresses, glowing neon emerald-mint "
            "energy crystals protruding from the dark rocky mouth, and a white armored extractor drill canopy overhead. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_research_center": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Ascension Research Center in 2D isometric view: a futuristic laboratory with twin "
            "curved pearl-white dome modules, tall dark charcoal-steel sensor spires, a central suspended glowing "
            "neon emerald-mint plasma containment sphere, and crisp glowing emerald telemetry strips. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_diplomatic_tower": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Diplomatic Beacon Tower in 2D isometric view: a sleek tall isometric relay spire "
            "with angular dark charcoal-steel buttresses cradling a gleaming pearl-white tower core, crowned at the "
            "apex by a blazing neon emerald-mint plasma torch beacon and precision antennae. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_bank": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Quantum Vault Bank in 2D isometric view: a fortified hexagonal bunker treasury with "
            "curved pearl-white blast armor shells, heavy dark charcoal-steel triangular buttresses, a recessed vault "
            "door with glowing neon emerald-mint security seals, and corner sensor pylons. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_financial_market": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Resource Exchange Financial Market in 2D isometric view: a sleek sci-fi isometric "
            "exchange pavilion with curved pearl-white canopy arches, dark charcoal-steel structural ribs, glowing "
            "neon emerald-mint holographic trading core at the center, and illuminated emerald reactor vents. "
            + PROMETHEUS_STYLE
        ),
    },
    # === PROMETHEUS Front Drones / Medevac ===
    "prometheus_recon_drone": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_VEH, PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Recon Drone in 3/4 front isometric view facing lower-right: a sleek aerodynamic hovering "
            "scout drone with glossy pearl-white forward cowling, dark charcoal-steel swept tail fins, a glowing neon "
            "emerald-mint angular sensor visor, and emerald hover thrusters underneath. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_maintenance_drone": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_VEH, PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Sync-Maintenance Drone in 3/4 front isometric view facing lower-right: a compact "
            "hovering support drone with curved pearl-white armored shell plates, dark charcoal-steel articulated "
            "repair pincers emitting a bright emerald-mint plasma sync-repair beam, and a glowing emerald core. "
            + PROMETHEUS_STYLE
        ),
    },
    "prometheus_medevac_helicopter": {
        "faction": "prometheus",
        "phase": "front",
        "refs": [PROM_VEH, PROM_HQ],
        "prompt": (
            "Design a PROMETHEUS Medevac VTOL Aircraft in 3/4 front isometric view facing lower-right: a sleek "
            "twin-rotor sci-fi VTOL transport with curved pearl-white fuselage, dark charcoal-steel tilt-wing nacelles "
            "glowing with neon emerald-mint thruster rings, sharp emerald cockpit visor, and a white/emerald med-pod underneath. "
            + PROMETHEUS_STYLE
        ),
    },
    # === ORACLE Back Views ===
    "oracle_trooper_back": {
        "faction": "oracle",
        "phase": "back",
        "refs_fn": lambda: [ORACLE_TROOPER],
        "prompt": (
            "Create the 3/4 rear isometric view of the ORACLE Watcher Trooper from the reference image, showing the "
            "back of the obsidian-purple helmet, shoulder prism emitter, gold-trimmed back armor, and glowing cyan rifle barrel. "
            + BACK_VIEW_SUFFIX + " " + ORACLE_STYLE
        ),
    },
    "oracle_champion_back": {
        "faction": "oracle",
        "phase": "back",
        "refs_fn": lambda: [ORACLE_CHAMPION],
        "prompt": (
            "Create the 3/4 rear isometric view of the ORACLE Seer Champion from the reference image, showing the "
            "floating crown of cyan crystal shards behind the obsidian-purple hooded coat with gold trim and cyan rifle. "
            + BACK_VIEW_SUFFIX + " " + ORACLE_STYLE
        ),
    },
    "oracle_vehicle_back": {
        "faction": "oracle",
        "phase": "back",
        "refs_fn": lambda: [ORACLE_VEH],
        "prompt": (
            "Create the 3/4 rear isometric view of the ORACLE Prism Hover-Tank from the reference image, showing the "
            "rear obsidian-purple and gold armor plating, glowing cyan rear thruster pods, and prism cannon turret rotated away. "
            + BACK_VIEW_SUFFIX + " " + ORACLE_STYLE
        ),
    },
    "oracle_recon_drone_back": {
        "faction": "oracle",
        "phase": "back",
        "refs_fn": lambda: [resolve_front_ref("oracle", "oracle_recon_drone")],
        "prompt": (
            "Create the 3/4 rear isometric view of the ORACLE Quantum Recon Drone from the reference image, showing the "
            "rear swept obsidian-purple fins, gold trim spine, and glowing cyan thruster rings facing away toward upper-right. "
            + BACK_VIEW_SUFFIX + " " + ORACLE_STYLE
        ),
    },
    "oracle_maintenance_drone_back": {
        "faction": "oracle",
        "phase": "back",
        "refs_fn": lambda: [resolve_front_ref("oracle", "oracle_maintenance_drone")],
        "prompt": (
            "Create the 3/4 rear isometric view of the ORACLE Sync-Maintenance Drone from the reference image, showing "
            "the rear octahedral obsidian-purple and gold capacitor housing and glowing cyan exhaust core facing upper-right. "
            + BACK_VIEW_SUFFIX + " " + ORACLE_STYLE
        ),
    },
    "oracle_medevac_helicopter_back": {
        "faction": "oracle",
        "phase": "back",
        "refs_fn": lambda: [resolve_front_ref("oracle", "oracle_medevac_helicopter")],
        "prompt": (
            "Create the 3/4 rear isometric view of the ORACLE Medevac VTOL Aircraft from the reference image, showing the "
            "rear obsidian-purple cargo ramp, twin gold-trimmed tail stabilizers, and glowing cyan thruster nacelles. "
            + BACK_VIEW_SUFFIX + " " + ORACLE_STYLE
        ),
    },
    # === PROMETHEUS Back Views ===
    "prometheus_trooper_back": {
        "faction": "prometheus",
        "phase": "back",
        "refs_fn": lambda: [PROM_TROOPER],
        "prompt": (
            "Create the 3/4 rear isometric view of the PROMETHEUS Vanguard Trooper from the reference image, showing the "
            "pearl-white back armor, glowing neon emerald-mint segmented spine conduit, dark steel legs, and plasma rifle. "
            + BACK_VIEW_SUFFIX + " " + PROMETHEUS_STYLE
        ),
    },
    "prometheus_champion_back": {
        "faction": "prometheus",
        "phase": "back",
        "refs_fn": lambda: [PROM_CHAMPION],
        "prompt": (
            "Create the 3/4 rear isometric view of the PROMETHEUS Disruptor Champion from the reference image, showing the "
            "flowing glowing emerald-mint scarf/cloak over pearl-white back armor, dark charcoal joints, and emerald energy blade. "
            + BACK_VIEW_SUFFIX + " " + PROMETHEUS_STYLE
        ),
    },
    "prometheus_vehicle_back": {
        "faction": "prometheus",
        "phase": "back",
        "refs_fn": lambda: [PROM_VEH],
        "prompt": (
            "Create the 3/4 rear isometric view of the PROMETHEUS Solar Tank from the reference image, showing the rear "
            "twin cylindrical exhaust turbines, pearl-white rear armor hull, emerald side intake vents, and twin-barrel turret away. "
            + BACK_VIEW_SUFFIX + " " + PROMETHEUS_STYLE
        ),
    },
    "prometheus_recon_drone_back": {
        "faction": "prometheus",
        "phase": "back",
        "refs_fn": lambda: [resolve_front_ref("prometheus", "prometheus_recon_drone")],
        "prompt": (
            "Create the 3/4 rear isometric view of the PROMETHEUS Recon Drone from the reference image, showing the rear "
            "dark charcoal-steel thruster exhausts, pearl-white top carapace, and glowing emerald exhaust vents facing upper-right. "
            + BACK_VIEW_SUFFIX + " " + PROMETHEUS_STYLE
        ),
    },
    "prometheus_maintenance_drone_back": {
        "faction": "prometheus",
        "phase": "back",
        "refs_fn": lambda: [resolve_front_ref("prometheus", "prometheus_maintenance_drone")],
        "prompt": (
            "Create the 3/4 rear isometric view of the PROMETHEUS Sync-Maintenance Drone from the reference image, showing "
            "the rear curved pearl-white reactor shell, dark charcoal vent fins, and emerald plasma conduit facing upper-right. "
            + BACK_VIEW_SUFFIX + " " + PROMETHEUS_STYLE
        ),
    },
    "prometheus_medevac_helicopter_back": {
        "faction": "prometheus",
        "phase": "back",
        "refs_fn": lambda: [resolve_front_ref("prometheus", "prometheus_medevac_helicopter")],
        "prompt": (
            "Create the 3/4 rear isometric view of the PROMETHEUS Medevac VTOL Aircraft from the reference image, showing "
            "the rear white/charcoal cargo hatch, tail stabilizers, and glowing neon emerald-mint thruster nacelles facing upper-right. "
            + BACK_VIEW_SUFFIX + " " + PROMETHEUS_STYLE
        ),
    },
}


def encode_image_part(path: Path) -> dict:
    ext = path.suffix.lower()
    mime = "image/jpeg" if ext in (".jpg", ".jpeg") else "image/png"
    b64 = base64.b64encode(path.read_bytes()).decode("ascii")
    return {"type": "image", "mime_type": mime, "data": b64}


def extract_image_b64(resp_json: dict) -> str:
    for step in resp_json.get("steps", []):
        if step.get("type") == "model_output":
            for part in step.get("content", []):
                if part.get("type") == "image" and part.get("data"):
                    return str(part["data"])
    for out in resp_json.get("outputs", []):
        if out.get("type") == "image" and out.get("data"):
            return str(out["data"])
    return ""


def call_gemini(api_key: str, prompt: str, refs: list[Path]) -> bytes:
    input_parts: list[dict] = [{"type": "text", "text": prompt}]
    for rp in refs:
        if not rp.exists():
            raise FileNotFoundError(f"Missing reference: {rp}")
        input_parts.append(encode_image_part(rp))
    payload = {
        "model": GEMINI_MODEL,
        "input": input_parts,
        "response_format": {
            "type": "image",
            "mime_type": "image/jpeg",
            "aspect_ratio": "1:1",
            "image_size": "1K",
        },
    }
    req = urllib.request.Request(
        GEMINI_URL,
        data=json.dumps(payload).encode("utf-8"),
        method="POST",
        headers={
            "x-goog-api-key": api_key,
            "Content-Type": "application/json",
            "Api-Revision": "2026-05-20",
        },
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        raw = resp.read().decode("utf-8")
    parsed = json.loads(raw)
    img_b64 = extract_image_b64(parsed)
    if not img_b64:
        raise RuntimeError(f"Gemini returned no image: {raw[:400]}")
    return base64.b64decode(img_b64)


def call_openai_edit(api_key: str, prompt: str, ref_path: Path) -> bytes:
    boundary = f"----CodexBoundary{uuid.uuid4().hex}"
    fields = {
        "model": "gpt-image-1",
        "prompt": prompt.replace("on a 100% pure solid white (#FFFFFF) background", "on a fully transparent background"),
        "n": "1",
        "size": "1024x1024",
        "quality": "medium",
        "background": "transparent",
        "output_format": "png",
    }
    parts: list[bytes] = []
    for name, value in fields.items():
        parts.append(
            f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode("utf-8")
        )
    mime = "image/jpeg" if ref_path.suffix.lower() in (".jpg", ".jpeg") else "image/png"
    parts.append(
        (
            f'--{boundary}\r\nContent-Disposition: form-data; name="image"; filename="{ref_path.name}"\r\n'
            f"Content-Type: {mime}\r\n\r\n"
        ).encode("utf-8")
        + ref_path.read_bytes()
        + b"\r\n"
    )
    parts.append(f"--{boundary}--\r\n".encode("utf-8"))
    req = urllib.request.Request(
        "https://api.openai.com/v1/images/edits",
        data=b"".join(parts),
        method="POST",
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": f"multipart/form-data; boundary={boundary}",
        },
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        raw = resp.read().decode("utf-8")
    parsed = json.loads(raw)
    data = parsed.get("data", [])
    if not data or "b64_json" not in data[0]:
        raise RuntimeError(f"OpenAI returned no image: {raw[:400]}")
    return base64.b64decode(data[0]["b64_json"])


def generate_one(job_id: str, gemini_key: str, openai_key: str, overwrite: bool = False) -> str:
    spec = JOBS[job_id]
    faction = spec["faction"]
    out_dir = ORIG_BASE / faction
    out_dir.mkdir(parents=True, exist_ok=True)
    jpg_out = out_dir / f"{job_id}_orig.jpg"
    png_out = out_dir / f"{job_id}_orig.png"
    if not overwrite and (jpg_out.exists() or png_out.exists()):
        existing = jpg_out if jpg_out.exists() else png_out
        return f"SKIP (exists): {existing.name}"

    refs = spec["refs_fn"]() if "refs_fn" in spec else spec["refs"]
    if gemini_key:
        try:
            img_bytes = call_gemini(gemini_key, spec["prompt"], refs)
            jpg_out.write_bytes(img_bytes)
            return f"GENERATED [Gemini]: {jpg_out.name}"
        except Exception as g_exc:
            if not openai_key:
                raise RuntimeError(f"{job_id} Gemini failed: {g_exc}") from g_exc
            print(f"WARN {job_id}: Gemini failed ({g_exc}); falling back to OpenAI...", flush=True)

    if openai_key:
        img_bytes = call_openai_edit(openai_key, spec["prompt"], refs[0])
        png_out.write_bytes(img_bytes)
        return f"GENERATED [OpenAI]: {png_out.name}"

    raise RuntimeError(f"No API key available for {job_id}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--phase", choices=["front", "back", "all"], default="all")
    parser.add_argument("--only", nargs="*", help="Specific asset ids")
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    gemini_key = os.environ.get("GEMINI_API_KEY", "").strip()
    openai_key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not gemini_key and not openai_key:
        print("ERROR: Neither GEMINI_API_KEY nor OPENAI_API_KEY is set.", file=sys.stderr)
        return 2

    if args.only:
        targets = args.only
    elif args.phase == "all":
        targets = list(JOBS.keys())
    else:
        targets = [k for k, v in JOBS.items() if v["phase"] == args.phase]

    for jid in targets:
        if jid not in JOBS:
            print(f"ERROR: Unknown job id: {jid}", file=sys.stderr)
            return 2

    failures: list[str] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        futs = {pool.submit(generate_one, jid, gemini_key, openai_key, args.overwrite): jid for jid in targets}
        for fut in concurrent.futures.as_completed(futs):
            jid = futs[fut]
            try:
                msg = fut.result()
                print(msg, flush=True)
            except Exception as exc:
                failures.append(f"{jid}: {exc}")
                print(f"ERROR {jid}: {exc}", file=sys.stderr, flush=True)

    if failures:
        print(f"FAILED {len(failures)}/{len(targets)} jobs.", file=sys.stderr)
        return 1
    print(f"COMPLETED {len(targets)}/{len(targets)} jobs.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
