"""flint's linmos call site (askapsoft image)."""

from __future__ import annotations

from pathlib import Path

import pytest


def test_linmos_images(container, packaged_images: list[Path], tmp_path: Path):
    # flint dropped linmos for patchwork (flint-crew/flint#486); older flint has it.
    linmos = pytest.importorskip(
        "flint.coadd.linmos", reason="this flint has no linmos call site"
    )
    LinmosOptions, linmos_images = linmos.LinmosOptions, linmos.linmos_images

    result = linmos_images(
        images=packaged_images,
        linmos_options=LinmosOptions(base_output_name=tmp_path / "linmos_field"),
        container=container("askapsoft"),
    )

    assert result.image_fits.exists()
    assert result.weight_fits.exists()
