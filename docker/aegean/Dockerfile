# AegeanTools (aegean, BANE and friends) from treasure-island, in /opt/venv.
# Build with: docker buildx bake aegean

FROM build-base AS build
ARG AEGEAN
COPY --from=uv /uv /usr/local/bin/uv
# uv must use Ubuntu's Python, which the published image also has, and compile
# the bytecode: Apptainer images are read-only, so it can't be written later.
ENV UV_PYTHON_DOWNLOADS=never \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_NO_CACHE=1
COPY --from=aegean-src / /src/aegean
# The git context has no .git directory, so hatch-vcs needs the version; a
# commit is given as 0+g<commit>. The dependencies come from uv.lock.
RUN version="${AEGEAN#v}" \
 && case "${version}" in ""|*[!0-9.]*) version="0+g${AEGEAN}" ;; esac \
 && SETUPTOOLS_SCM_PRETEND_VERSION="${version}" \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    uv sync --project /src/aegean --python /usr/bin/python3 \
        --frozen --no-dev --no-editable

FROM runtime-base AS aegean
COPY --from=build /opt/venv /opt/venv
ENV PATH=/opt/venv/bin:${PATH}
