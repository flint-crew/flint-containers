"""flint's potato call sites: peel_configuration.py and hot_potato."""

from __future__ import annotations

from pathlib import Path

import numpy as np
from casacore.tables import table


def test_potato_config_and_peel(container, ms_example: Path, tmp_path: Path):
    from flint.options import MS
    from flint.peel.potato import (
        PotatoConfigOptions,
        PotatoPeelArguments,
        PotatoPeelOptions,
        create_run_potato_config,
        create_run_potato_peel,
    )

    potato = container("potato")
    ms = MS(path=ms_example, column="DATA")

    config = create_run_potato_config(
        potato_container=potato,
        ms_path=ms,
        potato_config_options=PotatoConfigOptions(
            image_size=512,
            image_channels=1,
            peel_size=256,
            peel_channels=1,
            peel_nmiter=1,
        ),
    )
    assert config.config_path.exists()

    # Peel a made-up source at the phase centre; this only checks the run completes.
    with table(str(ms_example / "FIELD"), ack=False) as tab:
        ra, dec = np.degrees(tab.getcol("PHASE_DIR")[0, 0])
    create_run_potato_peel(
        potato_container=potato,
        ms=ms,
        potato_peel_arguments=PotatoPeelArguments(
            ms=ms_example,
            ras=[ra],
            decs=[dec],
            peel_fovs=[0.1],
            image_fov=1.0,
            n=["test"],
        ),
        potato_peel_options=PotatoPeelOptions(
            c=config.config_path, tmp=tmp_path, minpeelflux=0.0
        ),
    )


def test_potato_gaincal(container, ms_example: Path):
    """potato's self-calibration of a bright peel, through CASA's gaincal.

    potato uses casatasks in its own process if it can import it, but beside
    python-casacore that can crash
    (https://github.com/casacore/python-casacore/issues/251). The image leaves
    it out of potato's Python, so potato runs gaincal through `casa` instead.
    """
    from flint.sclient import run_singularity_command

    potato = container("potato")

    # gaincal needs a model: use a copy of the data.
    with table(str(ms_example), readonly=False, ack=False) as tab:
        description = tab.getcoldesc("DATA")
        description["name"] = "MODEL_DATA"
        tab.addcols(description)
        tab.putcol("MODEL_DATA", tab.getcol("DATA"))

    caltable = ms_example.parent / "potato.gcal"
    code = (
        "from potato.wrappers import CASA6, gaincal_wrapper; "
        "assert not CASA6, 'casatasks is importable beside python-casacore'; "
        f"gaincal_wrapper(ms='{ms_example}', caltable='{caltable}', "
        "solint=60, calmode='p')"
    )
    run_singularity_command(
        image=potato, command=["python", "-c", code], bind_dirs=[ms_example.parent]
    )
    log = Path(f"{caltable}.log")  # written by potato
    assert (caltable / "table.dat").exists(), log.read_text() if log.exists() else ""
