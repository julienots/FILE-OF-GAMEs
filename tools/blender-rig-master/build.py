"""Build the downloadable agent packages and install the Claude Code subagent.

    python3 tools/blender-rig-master/build.py

Outputs (dist/):
  terrain_adaptive_rig.zip              Blender 4.2+ extension
  blender-rig-master-claude-skill.zip   claude.ai skill (Settings > Capabilities > Skills)
  blender-rig-master-chatgpt.zip        Custom GPT: instructions + knowledge files
and writes <repo>/.claude/agents/blender-rig-master.md
"""

import os
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
DIST = os.path.join(HERE, "dist")
ADDON = os.path.join(HERE, "blender", "terrain_adaptive_rig")
AUDIT = os.path.join(HERE, "blender", "rig_audit.py")
KNOW = os.path.join(HERE, "knowledge")
PROMPT = open(os.path.join(HERE, "agent", "PROMPT.md"), encoding="utf-8").read().strip()
REFS = sorted(f for f in os.listdir(KNOW) if f.endswith(".md"))
ADDON_FILES = sorted(f for f in os.listdir(ADDON) if f.endswith((".py", ".toml")))
FIXED = (2026, 1, 1, 0, 0, 0)  # fixed timestamps: identical inputs give identical zips

DESCRIPTION = (
    "Expert Blender control rigs and realistic character/NPC animation of every kind: IK/FK, "
    "reverse foot, Rigify, correctives, walk, run, jumps, landings, climbing, calisthenics, combat, "
    "NPC idles, terrain-adaptive feet and ballistic jumps that react to slope, "
    "surface, texture masks and mesh attributes (sink, slip, roughness), rig audit and "
    "glTF/Godot export. Use for any rigging, character animation or locomotion task in Blender."
)


def add(z, arc, path=None, data=None):
    info = zipfile.ZipInfo(arc, FIXED)
    info.compress_type = zipfile.ZIP_DEFLATED
    info.external_attr = 0o644 << 16
    if data is None:
        with open(path, "rb") as fh:
            data = fh.read()
    z.writestr(info, data if isinstance(data, bytes) else data.encode("utf-8"))


def addon_zip(path):
    with zipfile.ZipFile(path, "w") as z:
        for f in ADDON_FILES:
            add(z, f, os.path.join(ADDON, f))


def claude_code_agent():
    head = (
        "---\n"
        "name: blender-rig-master\n"
        "description: " + DESCRIPTION + "\n"
        "model: opus\n"
        "---\n\n"
    )
    note = (
        "\n\n## Fichiers dans ce dépôt\n"
        "- Références : `tools/blender-rig-master/knowledge/` (lis celles du sujet avant d'agir).\n"
        "- Add-on : `tools/blender-rig-master/blender/terrain_adaptive_rig/`, audit : `tools/blender-rig-master/blender/rig_audit.py`.\n"
        "- Tests headless : `tools/blender-rig-master/tests/` (Blender comme module Python : `pip install bpy`). "
        "Relance-les après toute modification de l'add-on et n'annonce jamais un test non exécuté.\n"
    )
    return head + PROMPT + note


def skill_md():
    head = "---\nname: blender-rig-master\ndescription: " + DESCRIPTION + "\n---\n\n"
    files = (
        "\n\n## Fichiers de ce skill\n"
        + "".join("- `references/%s`\n" % r for r in REFS)
        + "- `scripts/terrain_adaptive_rig.zip` : extension Blender à donner à l'utilisateur.\n"
        "- `scripts/terrain_adaptive_rig/` : sources de l'add-on (lis `core.py` pour expliquer ou adapter le bake).\n"
        "- `scripts/rig_audit.py` : `blender -b scene.blend -P rig_audit.py -- NomArmature`.\n"
    )
    return head + PROMPT + files


def chatgpt_instructions():
    text = PROMPT + (
        "\n\n## Fichiers de connaissance\n"
        "Tu disposes de : " + ", ".join(REFS) + ", rig_audit.py et des sources de l'add-on "
        "(terrain_adaptive_rig__*.py). Cherche dedans avant de répondre. L'utilisateur installe "
        "l'add-on depuis terrain_adaptive_rig.zip fourni avec ce GPT ; tu ne peux pas exécuter Blender, "
        "donc tu donnes les commandes de test headless à lancer chez lui."
    )
    if len(text) > 8000:
        raise SystemExit("ChatGPT instructions exceed 8000 characters: %d" % len(text))
    return text


STARTERS = [
    "Rigge mon personnage humanoïde pour le jeu mobile, de la metarig à l'export Godot",
    "Mes pieds glissent et flottent sur un terrain en pente : comment corriger ?",
    "Fais réagir les pas à la boue, la neige et les flaques peintes dans ma texture",
    "Écris un cycle de marche réaliste pour un PNJ fatigué, valeurs chiffrées",
    "Anime un saut sur un rebord plus haut avec une réception lourde dans la boue",
]


def chatgpt_setup():
    return (
        "# Installer Blender Rig Master dans ChatGPT\n\n"
        "1. ChatGPT > Explorer les GPT > Créer > onglet Configurer.\n"
        "2. Nom : Blender Rig Master. Description : Control rigs Blender et animation réaliste de personnages, "
        "pieds adaptés au terrain.\n"
        "3. Instructions : coller tout le contenu de `INSTRUCTIONS.txt` (moins de 8000 caractères).\n"
        "4. Amorces de conversation :\n"
        + "".join("   - %s\n" % s for s in STARTERS)
        + "5. Connaissances : téléverser tous les fichiers du dossier `knowledge/`.\n"
        "6. Fonctionnalités : cocher Code Interpreter (lecture et édition des scripts). "
        "La recherche web est utile pour les changements d'API récents.\n"
        "7. Enregistrer (en privé ou par lien).\n\n"
        "Variante Projet ChatGPT : créer un projet, coller `INSTRUCTIONS.txt` dans les instructions du projet "
        "et ajouter les fichiers de `knowledge/`.\n\n"
        "L'extension Blender `terrain_adaptive_rig.zip` est dans ce paquet : Blender 4.2+ > Préférences > "
        "Extensions > menu déroulant > Installer depuis le disque.\n"
    )


def main():
    os.makedirs(DIST, exist_ok=True)
    addon_path = os.path.join(DIST, "terrain_adaptive_rig.zip")
    addon_zip(addon_path)

    with zipfile.ZipFile(os.path.join(DIST, "blender-rig-master-claude-skill.zip"), "w") as z:
        root = "blender-rig-master/"
        add(z, root + "SKILL.md", data=skill_md())
        for r in REFS:
            add(z, root + "references/" + r, os.path.join(KNOW, r))
        add(z, root + "scripts/rig_audit.py", AUDIT)
        add(z, root + "scripts/terrain_adaptive_rig.zip", addon_path)
        for f in ADDON_FILES:
            add(z, root + "scripts/terrain_adaptive_rig/" + f, os.path.join(ADDON, f))

    with zipfile.ZipFile(os.path.join(DIST, "blender-rig-master-chatgpt.zip"), "w") as z:
        add(z, "INSTRUCTIONS.txt", data=chatgpt_instructions())
        add(z, "SETUP.md", data=chatgpt_setup())
        add(z, "terrain_adaptive_rig.zip", addon_path)
        for r in REFS:
            add(z, "knowledge/" + r, os.path.join(KNOW, r))
        add(z, "knowledge/rig_audit.py", AUDIT)
        for f in ADDON_FILES:
            if f.endswith(".py"):
                add(z, "knowledge/terrain_adaptive_rig__" + f, os.path.join(ADDON, f))

    agents = os.path.join(REPO, ".claude", "agents")
    os.makedirs(agents, exist_ok=True)
    with open(os.path.join(agents, "blender-rig-master.md"), "w", encoding="utf-8") as fh:
        fh.write(claude_code_agent())

    for f in sorted(os.listdir(DIST)):
        print("%-40s %7d bytes" % (f, os.path.getsize(os.path.join(DIST, f))))
    print("installed .claude/agents/blender-rig-master.md")
    print("chatgpt instructions: %d / 8000 chars" % len(chatgpt_instructions()))


if __name__ == "__main__":
    main()
