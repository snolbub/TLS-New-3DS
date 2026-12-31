"""Settings for disposable, offline Azahar regression profiles only."""
from pathlib import Path

def seed_test_config(home: Path) -> Path:
    """Make initial startup deterministic without editing user configurations."""
    config=home/".config/azahar-emu/qt-config.ini"
    config.parent.mkdir(parents=True,exist_ok=True)
    config.write_text(
        "[Miscellaneous]\n"
        "check_for_update_on_start=false\n"
        "check_for_update_on_start\\default=false\n"
        "[UI]\n"
        "confirmClose=false\n"
        "confirmClose\\default=false\n"
    )
    return config
