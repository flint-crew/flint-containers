# Versions and build targets for every image.
#
#   docker buildx bake --print      show what would be built
#   docker buildx bake wsclean      build one image and the stages it needs
#   docker buildx bake              build all images
#   docker buildx bake test         run calibrate's own test suite
#
# Any variable can be overridden from the environment, for example
#   MARCH=x86-64-v3 TAG_SUFFIX=-x86-64-v3 docker buildx bake compiled
#
# https://docs.docker.com/build/bake/

# --- Versions -----------------------------------------------------------------

# https://hub.docker.com/_/ubuntu
variable "UBUNTU_IMAGE" {
  default = "ubuntu:24.04@sha256:fe81560990fae86dc4743202b2cb4d3df98d0bcf949173cecef15ce1127ef852"
}

# https://github.com/casacore/casacore
# 3.8 is not used yet; see "casacore version" in README.md.
variable "CASACORE" { default = "v3.7.1" }

# https://github.com/flint-crew/calibrate (no tags, so a commit)
variable "CALIBRATE" { default = "3e5e84a8606b44165e9db382611c6c7fbf397c9b" }

# https://gitlab.com/aroffringa/wsclean
variable "WSCLEAN" { default = "v3.8" }

# https://git.astron.nl/RD/idg (wsclean 3.8 needs >= 0.8.1)
variable "IDG" { default = "1.2.0" }

# https://git.astron.nl/RD/EveryBeam (wsclean 3.8 needs 0.9.x)
variable "EVERYBEAM" { default = "v0.9.1" }

# https://gitlab.com/aroffringa/aoflagger
variable "AOFLAGGER" { default = "v3.5.0" }

# https://gitlab.com/Sunmish/potato (no tags, so a commit)
variable "POTATO" { default = "1f7a1e3fece16b152675f32ab7dd57ef0d7035a0" }

# https://github.com/casacore/python-casacore (used by potato)
variable "PYTHON_CASACORE" { default = "v3.7.1" }

# https://github.com/flint-crew/treasure-island (flint's version of Aegean)
variable "AEGEAN" { default = "v2.5.0" }

# https://pypi.org/project/casatasks/ (NRAO only publishes wheels)
variable "CASA" { default = "6.7.6.14" }
variable "CASACONFIG" { default = "1.5.2" }

# https://github.com/rclone/rclone
variable "RCLONE" { default = "v1.75.2" }

# Go that compiles rclone. rclone's go.mod states the oldest Go it accepts
# (v1.75.2 needs >= 1.26.0); its releases are built with the newest 1.26.
# https://hub.docker.com/_/golang
variable "GOLANG_IMAGE" {
  default = "golang:1.26.11-trixie@sha256:fa340cb59ebeb1d53ac1cccfc334201d938fe5f3458003cccb767096d8e032b8"
}

# uv installs the Python packages while the images are built. It is not in the
# published images.
# https://github.com/astral-sh/uv/pkgs/container/uv
variable "UV_IMAGE" {
  default = "ghcr.io/astral-sh/uv:0.13.8@sha256:5cc1805e2426484abca4ad46ea783bab281fdb225fd82d8ce6d66a81254bac85"
}

# ASKAPsoft source is not publicly available, so this is CSIRO's image.
# https://hub.docker.com/r/csirocass/askapsoft
variable "ASKAPSOFT_IMAGE" {
  default = "csirocass/askapsoft:1.23.1-mpich@sha256:e96bd830fae4e01e1a41e4a70b3a5aa3d38df8a9a08adaed72e84a1c2804a083"
}

# NumPy used to compile casacore's Python converters
variable "BUILD_NUMPY" { default = "2.5.4" }

# casacore measures data. ASTRON only serves the latest copy; changing
# MEASURES_REFRESH downloads it again. The same applies to CASA's data.
variable "MEASURES_URL" { default = "https://www.astron.nl/iers/WSRT_Measures.ztar" }
variable "MEASURES_REFRESH" { default = "" }
variable "CASA_DATA_REFRESH" { default = "" }

# --- Build settings (set by CI) -------------------------------------------------

# Compiler CPU target for C++ code. Never "native", which would tune for the
# build machine. CI builds the portable targets "x86-64" (amd64) and "armv8-a"
# (arm64, including Apple Silicon), plus "x86-64-v3" and "x86-64-v4".
variable "MARCH" { default = "x86-64" }

# Appended to every tag, e.g. "-x86-64-v3"
variable "TAG_SUFFIX" { default = "" }

# Comma-separated list, e.g. "v2.0.0,latest"
variable "TAGS" { default = "dev" }

variable "REGISTRY" { default = "ghcr.io/flint-crew" }
variable "PLATFORMS" { default = "linux/amd64" }

# Registry build cache; leave empty for local builds
variable "CACHE_REF" { default = "" }
variable "CACHE_PUSH" { default = false }
# Empty: main's cache. Set (e.g. "pr-12") to write a separate cache that is
# read before main's, so a branch never overwrites main's cache.
variable "CACHE_SCOPE" { default = "" }

# Commit recorded in the images. CI sets it only for the images it publishes,
# so that other builds of the same sources give identical images.
variable "REVISION" { default = "" }

# --- Helpers --------------------------------------------------------------------

function "tags" {
  params = [name]
  result = [for t in split(",", TAGS) : "${REGISTRY}/${name}:${trimspace(t)}${TAG_SUFFIX}"]
}

function "cache_from" {
  params = [name]
  result = cache_from_march(name, MARCH)
}

function "cache_to" {
  params = [name]
  result = cache_to_march(name, MARCH)
}

function "cache_from_march" {
  params = [name, march]
  result = CACHE_REF == "" ? [] : concat(
    CACHE_SCOPE == "" ? [] : ["type=registry,ref=${CACHE_REF}:${name}-${march}-${CACHE_SCOPE}"],
    ["type=registry,ref=${CACHE_REF}:${name}-${march}"],
  )
}

function "cache_to_march" {
  params = [name, march]
  result = CACHE_REF != "" && CACHE_PUSH ? ["type=registry,ref=${CACHE_REF}:${name}-${march}${CACHE_SCOPE == "" ? "" : "-${CACHE_SCOPE}"},mode=max,ignore-error=true"] : []
}

function "git" {
  params = [url, ref]
  result = "${url}#${ref}"
}

# --- Groups -----------------------------------------------------------------------

# All published images (amd64)
group "default" {
  targets = ["calibrate", "wsclean", "aoflagger", "potato", "aegean", "casa", "askapsoft", "rclone"]
}

# Images with compiled code, built once per CPU target
group "compiled" {
  targets = ["calibrate", "wsclean", "aoflagger", "potato"]
}

# Images available for arm64 (casa and askapsoft are amd64-only upstream)
group "arm64" {
  targets = ["calibrate", "wsclean", "aoflagger", "potato", "aegean", "rclone"]
}

group "test" {
  targets = ["calibrate-test"]
}

# --- Shared stages ---------------------------------------------------------------

target "_common" {
  platforms = split(",", PLATFORMS)
  args = {
    UBUNTU_IMAGE     = UBUNTU_IMAGE
    MARCH            = MARCH
    MEASURES_URL     = MEASURES_URL
    MEASURES_REFRESH = MEASURES_REFRESH
    BUILD_NUMPY      = BUILD_NUMPY
  }
  labels = {
    "org.opencontainers.image.source"   = "https://github.com/flint-crew/flint-containers"
    "org.opencontainers.image.revision" = REVISION
    "io.github.flint-crew.ubuntu"       = UBUNTU_IMAGE
  }
}

target "_base" {
  inherits = ["_common"]
  context  = "docker/base"
}

# Only the casacore stages get the casacore source, so that changing CASACORE
# leaves build-base and runtime-base (and the images on them) unchanged.
target "_casacore" {
  inherits = ["_base"]
  contexts = {
    casacore-src = git("https://github.com/casacore/casacore.git", CASACORE)
  }
}

# Its own cache: the images that start from it are built after it, so their
# caches are read too late to supply it.
target "build-base" {
  inherits   = ["_base"]
  target     = "build-base"
  cache-from = cache_from("build-base")
  cache-to   = cache_to("build-base")
}

target "runtime-base" {
  inherits   = ["_base"]
  target     = "runtime-base"
  cache-from = cache_from("runtime-base")
  cache-to   = cache_to("runtime-base")
}

target "casacore-build" {
  inherits   = ["_casacore"]
  target     = "casacore-build"
  cache-from = cache_from("casacore-build")
  cache-to   = cache_to("casacore-build")
}

target "casacore" {
  inherits   = ["_casacore"]
  target     = "casacore"
  cache-from = cache_from("casacore")
  cache-to   = cache_to("casacore")
}

# Contexts for images built on casacore
target "_on_casacore" {
  inherits = ["_common"]
  contexts = {
    casacore-build = "target:casacore-build"
    casacore       = "target:casacore"
  }
}

# --- Images ---------------------------------------------------------------------

target "calibrate" {
  inherits = ["_on_casacore"]
  context  = "docker/calibrate"
  target   = "calibrate"
  contexts = {
    calibrate-src = git("https://github.com/flint-crew/calibrate.git", CALIBRATE)
  }
  tags       = tags("calibrate")
  cache-from = cache_from("calibrate")
  cache-to   = cache_to("calibrate")
  labels = {
    "io.github.flint-crew.casacore"  = CASACORE
    "io.github.flint-crew.calibrate" = CALIBRATE
    "io.github.flint-crew.march"     = MARCH
  }
}

target "calibrate-test" {
  inherits = ["calibrate"]
  target   = "test"
  contexts = {
    python-casacore-src = git("https://github.com/casacore/python-casacore.git", PYTHON_CASACORE)
    uv                  = "docker-image://${UV_IMAGE}"
  }
  args = {
    PYTHON_CASACORE = PYTHON_CASACORE
  }
  # Its own cache: calibrate's is written later in the same CI run and would
  # replace this one, losing the test stage.
  cache-from = concat(cache_from("calibrate-test"), cache_from("calibrate"))
  cache-to   = cache_to("calibrate-test")
  tags     = []
  output   = ["type=cacheonly"]
}

target "wsclean" {
  inherits = ["_on_casacore"]
  context  = "docker/wsclean"
  contexts = {
    wsclean-src   = git("https://gitlab.com/aroffringa/wsclean.git", WSCLEAN)
    idg-src       = git("https://git.astron.nl/RD/idg.git", IDG)
    everybeam-src = git("https://git.astron.nl/RD/EveryBeam.git", EVERYBEAM)
  }
  tags       = tags("wsclean")
  cache-from = cache_from("wsclean")
  cache-to   = cache_to("wsclean")
  labels = {
    "io.github.flint-crew.casacore"  = CASACORE
    "io.github.flint-crew.wsclean"   = WSCLEAN
    "io.github.flint-crew.idg"       = IDG
    "io.github.flint-crew.everybeam" = EVERYBEAM
    "io.github.flint-crew.march"     = MARCH
  }
}

target "aoflagger" {
  inherits = ["_on_casacore"]
  context  = "docker/aoflagger"
  contexts = {
    aoflagger-src = git("https://gitlab.com/aroffringa/aoflagger.git", AOFLAGGER)
  }
  tags       = tags("aoflagger")
  cache-from = cache_from("aoflagger")
  cache-to   = cache_to("aoflagger")
  labels = {
    "io.github.flint-crew.casacore"  = CASACORE
    "io.github.flint-crew.aoflagger" = AOFLAGGER
    "io.github.flint-crew.march"     = MARCH
  }
}

# casa is amd64-only, and bake builds target contexts even when unused
POTATO_HAS_CASA = contains(split(",", PLATFORMS), "linux/amd64")

target "potato" {
  inherits = ["_common"]
  context  = "docker/potato"
  contexts = merge(
    {
      casacore-build      = "target:casacore-build"
      wsclean             = "target:wsclean"
      python-casacore-src = git("https://github.com/casacore/python-casacore.git", PYTHON_CASACORE)
      potato-src          = git("https://gitlab.com/Sunmish/potato.git", POTATO)
      uv                  = "docker-image://${UV_IMAGE}"
    },
    POTATO_HAS_CASA ? { casa = "target:casa" } : {},
  )
  args = {
    PYTHON_CASACORE = PYTHON_CASACORE
  }
  tags       = tags("potato")
  cache-from = cache_from("potato")
  cache-to   = cache_to("potato")
  labels = merge(
    {
      "io.github.flint-crew.casacore"        = CASACORE
      "io.github.flint-crew.python-casacore" = PYTHON_CASACORE
      "io.github.flint-crew.wsclean"         = WSCLEAN
      "io.github.flint-crew.potato"          = POTATO
      "io.github.flint-crew.march"           = MARCH
    },
    POTATO_HAS_CASA ? { "io.github.flint-crew.casatasks" = CASA } : {},
  )
}

target "aegean" {
  inherits = ["_common"]
  context  = "docker/aegean"
  contexts = {
    build-base   = "target:build-base"
    runtime-base = "target:runtime-base"
    aegean-src   = git("https://github.com/flint-crew/treasure-island.git", AEGEAN)
    uv           = "docker-image://${UV_IMAGE}"
  }
  args = {
    AEGEAN = AEGEAN
  }
  tags       = tags("aegean")
  cache-from = cache_from("aegean")
  cache-to   = cache_to("aegean")
  labels = {
    "io.github.flint-crew.aegean" = AEGEAN
  }
}

target "casa" {
  inherits  = ["_common"]
  context   = "docker/casa"
  platforms = ["linux/amd64"] # NRAO's wheels are x86_64 only
  contexts = {
    build-base   = "target:build-base"
    runtime-base = "target:runtime-base"
    uv           = "docker-image://${UV_IMAGE}"
  }
  args = {
    CASA              = CASA
    CASACONFIG        = CASACONFIG
    CASA_DATA_REFRESH = CASA_DATA_REFRESH
  }
  tags       = tags("casa")
  # One cache for every amd64 job: casa has no compiled code
  cache-from = cache_from_march("casa", "x86-64")
  cache-to   = cache_to_march("casa", "x86-64")
  labels = {
    "io.github.flint-crew.casatasks" = CASA
  }
}

target "askapsoft" {
  inherits = ["_common"]
  context  = "docker/askapsoft"
  args = {
    ASKAPSOFT_IMAGE = ASKAPSOFT_IMAGE
  }
  tags = tags("askapsoft")
  labels = {
    "io.github.flint-crew.askapsoft" = ASKAPSOFT_IMAGE
  }
}

# Built once per platform, not per CPU target like the "compiled" group, as Go
# code gains little from it. Its x86-64-v3/v4 tags copy the portable image.
target "rclone" {
  inherits = ["_common"]
  context  = "docker/rclone"
  contexts = {
    runtime-base = "target:runtime-base"
    rclone-src   = git("https://github.com/rclone/rclone.git", RCLONE)
  }
  args = {
    GOLANG_IMAGE = GOLANG_IMAGE
    RCLONE       = RCLONE
  }
  tags       = tags("rclone")
  cache-from = cache_from("rclone")
  cache-to   = cache_to("rclone")
  labels = {
    "io.github.flint-crew.rclone" = RCLONE
    "io.github.flint-crew.go"     = GOLANG_IMAGE
  }
}
