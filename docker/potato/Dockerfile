# potato, on top of the wsclean image it calls.
# python-casacore is built against the image's casacore rather than using the
# PyPI wheel, which bundles its own copy.
#
# potato self-calibrates bright peels with CASA's gaincal, bandpass and
# flagdata. On amd64 the image has the casa image's `casa` command, in its own
# Python environment. casatasks must not be importable from potato's Python:
# potato would then load it beside python-casacore, and the two casacore copies
# clash (https://github.com/casacore/python-casacore/issues/251). Without it,
# potato runs each task as `casa ... -c "<task>(...)"` in a separate process.
# Build with: docker buildx bake potato

ARG TARGETARCH

FROM casacore-build AS build
ARG MARCH
ARG BUILD_NUMPY
ARG PYTHON_CASACORE
COPY --from=uv /uv /usr/local/bin/uv
# uv must use Ubuntu's Python, which the published image also has, and compile
# the bytecode: Apptainer images are read-only, so it can't be written later.
ENV UV_PYTHON_DOWNLOADS=never \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_NO_CACHE=1
COPY --from=python-casacore-src / /src/python-casacore
# The git context has no .git directory, so setuptools-scm needs the version;
# a commit is given as 0+g<commit>.
RUN version="${PYTHON_CASACORE#v}" \
 && case "${version}" in ""|*[!0-9.]*) version="0+g${PYTHON_CASACORE}" ;; esac \
 && uv venv --python /usr/bin/python3 /opt/venv \
 && uv pip install --python /opt/venv/bin/python "numpy==${BUILD_NUMPY}" \
 && SETUPTOOLS_SCM_PRETEND_VERSION="${version}" \
    uv pip install --python /opt/venv/bin/python \
        --config-settings=cmake.define.CASACORE_ROOT_DIR=/opt/casacore \
        --config-settings=cmake.define.BUILD_TESTING=OFF \
        --config-settings=cmake.define.CMAKE_CXX_FLAGS="-march=${MARCH} -mtune=generic" \
        /src/python-casacore
# A separate step, so that changing POTATO doesn't rebuild python-casacore.
COPY --from=potato-src / /src/potato
RUN uv pip install --python /opt/venv/bin/python /src/potato

FROM wsclean AS potato-common
COPY --from=build /opt/venv /opt/venv
ENV PATH=/opt/venv/bin:${PATH}

# NRAO publishes casatools wheels for x86_64 Linux only, so arm64 has no CASA.
# docker-bake.hcl supplies the casa context for amd64 builds only.
FROM potato-common AS potato-arm64

# /opt/casa/venv is left off PATH, so `python` stays potato's.
FROM potato-common AS potato-amd64
COPY --from=casa /opt/casa /opt/casa
COPY --from=casa /opt/casa-data /opt/casa-data
ENV PATH=${PATH}:/opt/casa/bin \
    CASASITECONFIG=/opt/casa/casasiteconfig.py

FROM potato-${TARGETARCH} AS potato
