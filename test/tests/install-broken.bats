#!/usr/bin/env bats
#
# An install fails when the beplus CLI it just installed cannot run, with what the CLI itself said,
# rather than logging an empty "installed :" and exiting 0, which let a Docker build cache a layer
# whose beplus was missing a shared library. These install stubs from a local mirror.

load shared-functions
load '../../node_modules/bats-support/load'
load '../../node_modules/bats-assert/load'


# What the loader prints for the real CLI on an image without libatomic.
LOADER_ERROR="beplus: error while loading shared libraries: libatomic.so.1: cannot open shared object file: No such file or directory"


function setup() {
  unset_n_env
  unset TMP_MIRROR_STUB
  setup_tmp_prefix
  cd "${TMP_PREFIX_DIR}" || exit 2
  echo '{ "cli": { "version": "2.54.0" } }' > beplus.estate.json
}


function teardown() {
  cd / || exit 2
  rm -rf "${TMP_PREFIX_DIR}" "${TMP_MIRROR_DIR}" "${TMP_OTHER_DIR}"
}


# Synopsis: setup_stub <shell code>
# A mirror whose beplus 2.54.0 runs <shell code>.
function setup_stub() {
  TMP_MIRROR_STUB="$1"
  setup_tmp_mirror 2.54.0
}


# Synopsis: assert_not_installed
# The last run failed, and logged nothing as installed.
function assert_not_installed() {
  assert_failure
  refute_output --partial "installed :"
  assert_output --partial "Error: copied beplus/2.54.0 to ${BE_PREFIX}/bin/beplus, but it cannot run"
}


@test "be auto and be install fail when the CLI cannot start, freshly downloaded or cached" {
  setup_stub "echo '${LOADER_ERROR}' >&2; exit 127"
  local command
  for command in "auto" "install 2.54.0" "2.54.0"; do
    rm -rf "${BE_PREFIX}/be" "${BE_PREFIX}/bin"

    # shellcheck disable=SC2086 # split into words on purpose
    run be ${command}
    assert_not_installed
    assert_output --partial "fetch :"
    assert_output --partial "exited with status 127"
    assert_output --partial "${LOADER_ERROR}"

    # shellcheck disable=SC2086
    run be ${command}
    assert_not_installed
    refute_output --partial "fetch :"
    assert_output --partial "exited with status 127"
    assert_output --partial "${LOADER_ERROR}"
  done
}


@test "a missing libatomic.so.1 names the package that has it" {
  setup_stub "echo '${LOADER_ERROR}' >&2; exit 127"

  run be auto
  assert_not_installed
  assert_output --partial "libatomic1 (Debian, Ubuntu)"
  assert_output --partial "libatomic (Amazon Linux, Fedora)"
}


@test "another failure shows the CLI's message, from stdout too, and names no package" {
  setup_stub "echo 'on stdout'; echo 'on stderr' >&2; exit 3"

  run be install 2.54.0
  assert_not_installed
  assert_output --partial "exited with status 3"
  assert_output --partial "on stdout"
  assert_output --partial "on stderr"
  refute_output --partial "libatomic"
}


@test "a CLI that exits 0 and prints no version is not installed" {
  setup_stub "echo; exit 0"

  run be auto
  assert_not_installed
  assert_output --partial "printed no version"
}


@test "the install fails when another beplus comes first on PATH" {
  setup_stub "exit 127"
  TMP_OTHER_DIR="$(mktemp -d)"
  printf '#!/bin/sh\necho "beplus CLI v1.0.0"\n' > "${TMP_OTHER_DIR}/beplus"
  chmod +x "${TMP_OTHER_DIR}/beplus"

  PATH="${TMP_OTHER_DIR}:${PATH}" run be auto
  assert_not_installed
}


@test "a CLI that runs is installed, freshly downloaded and cached" {
  setup_tmp_mirror 2.54.0
  local command
  for command in "auto" "install 2.54.0"; do
    rm -rf "${BE_PREFIX}/be" "${BE_PREFIX}/bin"

    # shellcheck disable=SC2086 # split into words on purpose
    run be ${command}
    assert_success
    assert_output --partial "fetch :"
    assert_output --partial "installed : beplus CLI v2.54.0"

    # shellcheck disable=SC2086
    run be ${command}
    assert_success
    refute_output --partial "fetch :"
    assert_output --partial "installed : beplus CLI v2.54.0"
  done
}


@test "a CLI that runs is installed when it also warns on stderr, and the warning is shown" {
  setup_stub "echo 'a warning' >&2; echo 'beplus CLI v2.54.0'"

  run be auto
  assert_success
  assert_output --partial "installed : beplus CLI v2.54.0"
  assert_output --partial "a warning"
}


@test "be --download only caches the CLI, and does not run it" {
  setup_stub "exit 127"

  run be --download 2.54.0
  assert_success
  [ -e "${BE_PREFIX}/be/versions/beplus/2.54.0/beplus" ]
  [ ! -e "${BE_PREFIX}/bin/beplus" ]
}
