"""Settings for disposable, offline Azahar regression profiles only."""
from pathlib import Path

def write_test_config(config: Path) -> Path:
    """Create a fresh regression config; never overwrite an existing file."""
    config.parent.mkdir(parents=True,exist_ok=True)
    with config.open("x") as f:
        f.write(
            "[Miscellaneous]\n"
            "check_for_update_on_start=false\n"
            "check_for_update_on_start\\default=false\n"
            "[UI]\n"
            "confirmClose=false\n"
            "confirmClose\\default=false\n"
        )
    return config

def seed_test_config(home: Path) -> Path:
    """Make initial startup deterministic without editing user configurations."""
    return write_test_config(home/".config/azahar-emu/qt-config.ini")

if __name__=="__main__":
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config",type=Path,help="New temporary config path")
    args=parser.parse_args()
    write_test_config(args.config)
